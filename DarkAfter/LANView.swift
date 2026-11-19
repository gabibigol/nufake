import SwiftUI
import Foundation
import Darwin

// MARK: - Modelo

struct NetHost: Identifiable {
    let id: String
    var ip: String
    var ports: [Int] = []
    var mdns: String? = nil
    var title: String? = nil

    var ident: String {
        if let t = title, !t.isEmpty { return t }
        if ports.contains(554) || ports.contains(8060) { return "câmera/stream" }
        if ports.contains(9100) { return "impressora" }
        if ports.contains(21) || ports.contains(22) { return "arquivo/servidor" }
        if ports.contains(3389) { return "RDP" }
        if ports.contains(8080) || ports.contains(5000) || ports.contains(3000) { return "app local" }
        if ports.contains(443) && !ports.contains(80) { return "serviço https" }
        if ports.contains(80) { return "HTTP (roteador/NAS)" }
        return "?"
    }
}

// MARK: - Socket helper: TCP connect scan rápido

func tcpOpen(_ host: String, _ port: UInt16, _ timeoutMs: Int32) -> Bool {
    let fd = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
    guard fd >= 0 else { return false }
    defer { close(fd) }

    let flags = fcntl(fd, F_GETFL, 0)
    _ = fcntl(fd, F_SETFL, flags | O_NONBLOCK)

    var addr = sockaddr_in()
    addr.sin_family = sa_family_t(AF_INET)
    addr.sin_port = port.bigEndian
    addr.sin_addr.s_addr = host.withCString { inet_addr($0) }

    let res = withUnsafePointer(to: &addr) { ptr in
        ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sp in
            Darwin.connect(fd, sp, socklen_t(MemoryLayout<sockaddr_in>.size))
        }
    }
    if res == 0 { return true }
    if errno != EINPROGRESS && errno != EAGAIN { return false }

    var pfd = pollfd(fd: fd, events: Int16(POLLOUT), revents: 0)
    let r = poll(&pfd, 1, timeoutMs)
    guard r == 1, pfd.revents & Int16(POLLOUT) != 0 else { return false }

    var soErr: Int32 = 0
    var len = socklen_t(MemoryLayout<Int32>.size)
    getsockopt(fd, SOL_SOCKET, SO_ERROR, &soErr, &len)
    return soErr == 0
}

// MARK: - Scanner

final class LANScanner: NSObject, ObservableObject {
    @Published var hosts: [NetHost] = []
    @Published var scanning = false
    @Published var progress = ""
    private var browser = NetServiceBrowser()

    func scan() {
        guard !scanning else { return }
        scanning = true
        hosts = []
        // recriar o browser também cancela a busca anterior
        // e dispara o alerta de permissao "Rede Local" ANTES do getifaddrs
        browser = NetServiceBrowser()
        browser.delegate = self
        browser.searchForServices(ofType: "_http._tcp.", inDomain: "")
        guard let net = interfaceIPv4(), net.prefix > 0 else {
            browser.stop()
            scanning = false
            progress = "Wi-Fi invisivel p/ o app — permita Rede Local (Ajustes) e repita"
            return
        }
        progress = "iniciando…"
        browser.searchForServices(ofType: "_airplay._tcp.", inDomain: "")
        browser.searchForServices(ofType: "_raop._tcp.", inDomain: "")

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let span = 32 - UInt32(net.prefix)
            let count = UInt32(min(span >= 32 ? 256 : 1 << span, 256))
            let ips: [UInt32] = (1..<max(count, 2)).map { net.base | $0 }
            let fastPorts: [Int] = [80, 443, 22, 53, 554, 3000, 5000, 8080, 8443, 9100, 3389]
            var open: [String: [Int]] = [:]
            let lock = NSLock()
            let chunkSize = 24

            for start in stride(from: 0, to: ips.count, by: chunkSize) {
                let end = min(start + chunkSize, ips.count)
                let chunk = Array(ips[start..<end])
                DispatchQueue.concurrentPerform(iterations: chunk.count) { i in
                    let ipStr = ipString(chunk[i])
                    var found: [Int] = []
                    for p in fastPorts {
                        if tcpOpen(ipStr, UInt16(p), 300) { found.append(p) }
                    }
                    if !found.isEmpty {
                        lock.lock()
                        open[ipStr] = found
                        lock.unlock()
                    }
                }
                DispatchQueue.main.async {
                    self.progress = "varredura \(end)/\(ips.count)…"
                }
            }

            DispatchQueue.main.async {
                self.hosts = open.keys.sorted().map { NetHost(id: $0, ip: $0, ports: open[$0] ?? []) }
                self.scanning = false
                self.progress = "fim — \(self.hosts.count) hosts ativos"
                self.fetchTitles()
            }
        }
    }

    private func fetchTitles() {
        for h in hosts where (h.ports.contains(80) || h.ports.contains(8080)) {
            let port = h.ports.first(where: { $0 == 80 || $0 == 8080 }) ?? 80
            guard let url = URL(string: "http://\(h.ip):\(port)/") else { continue }
            var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 2.5)
            req.httpMethod = "GET"
            req.setValue("Mozilla/5.0 (iPhone)", forHTTPHeaderField: "User-Agent")
            let ipKey = h.ip
            URLSession.shared.dataTask(with: req) { data, _, _ in
                var t: String? = nil
                if let d = data {
                    let s = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .isoLatin1) ?? ""
                    if let lo = s.range(of: "<title", options: .caseInsensitive),
                       let hi = s.range(of: "</title>", options: .caseInsensitive),
                       lo.upperBound <= hi.lowerBound {
                        let trimmed = s[lo.upperBound..<hi.lowerBound]
                            .trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty { t = String(trimmed.prefix(60)) }
                    }
                }
                DispatchQueue.main.async {
                    if let ix = self.hosts.firstIndex(where: { $0.ip == ipKey }), let tt = t {
                        self.hosts[ix].title = tt
                    }
                }
            }.resume()
        }
    }
}

extension LANScanner: NetServiceBrowserDelegate {
    func browser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        try? service.resolve(withTimeout: 4)
    }

    func browser(_ browser: NetServiceBrowser, didResolve service: NetService) {
        // addresses agora é [Data]? (4 bytes = IPv4)
        let ipAddr: String? = (service.addresses ?? []).first { $0.count == 4 }.map { d in
            "\(d[0]).\(d[1]).\(d[2]).\(d[3])"
        }
        let svcName = service.name
        DispatchQueue.main.async {
            guard let ip = ipAddr, let ix = self.hosts.firstIndex(where: { $0.ip == ip }) else { return }
            self.hosts[ix].mdns = svcName
        }
    }
}

// MARK: - View

struct LANView: View {
    @StateObject private var sc = LANScanner()

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                CardView(title: "minha rede") {
                    Text("celular: \(interfaceIPv4()?.selfIP ?? "sem Wi-Fi")")
                        .font(.system(size: 12, design: .monospaced))
                        .textSelection(.enabled)
                    Text("escaneia hosts vivos na mesma rede (TCP scan das portas comuns em até /24).")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                }

                CardView(title: "scanner lan") {
                    HStack {
                        Button(sc.scanning ? "VARRENDO…" : "VARRER REDE") { sc.scan() }
                            .buttonStyle(.borderedProminent)
                            .disabled(sc.scanning)
                        Spacer()
                        Text(sc.progress)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    ForEach(sc.hosts) { h in
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(h.ip)
                                    .font(.system(size: 13, weight: .bold, design: .monospaced))
                                Text(h.ident)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(Color(hex: 0x39FF88))
                                if let md = h.mdns {
                                    Text(md)
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                            }
                            Text("portas: " + h.ports.map(String.init).joined(separator: ", "))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.secondary)
                            if let t = h.title {
                                Text(t)
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(.orange)
                                    .lineLimit(1)
                            }
                        }
                        .padding(.vertical, 3)
                    }
                    if !sc.scanning && sc.hosts.isEmpty {
                        Text("[ aperte VARRER REDE ]")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                }
            }
            .padding(14)
        }
        .cyber()
    }
}
