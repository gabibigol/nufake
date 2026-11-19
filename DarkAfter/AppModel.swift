import SwiftUI
import Combine
import Darwin
import Network

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255.0,
                  green: Double((hex >> 8) & 0xFF) / 255.0,
                  blue: Double(hex & 0xFF) / 255.0)
    }
}

// Estado compartilhado entre todos os módulos
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published var events: [String] = []
    @Published var lastLat: Double?
    @Published var lastLon: Double?
    @Published var batteryLevel: Float = -1
    @Published var batteryCharging = false

    private init() {
        refreshBattery()
        LocalNetworkPoke.shared.poke()
    }

    func log(_ msg: String) {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        events.insert("\(f.string(from: Date()))  \(msg)", at: 0)
        if events.count > 300 {
            events.removeLast(events.count - 300)
        }
    }

    func refreshBattery() {
        let d = UIDevice.current
        d.isBatteryMonitoringEnabled = true
        batteryLevel = d.batteryLevel
        batteryCharging = (d.batteryState == .charging || d.batteryState == .full)
    }
}

// MARK: - Helpers de rede (usados pelas abas Rede e Painel)

func ipString(_ v: UInt32) -> String {
    return "\(UInt8(v >> 24)).\(UInt8(v >> 16)).\(UInt8(v >> 8)).\(UInt8(v))"
}

func interfaceIPv4() -> (base: UInt32, prefix: Int, selfIP: String)? {
    var ifap: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&ifap) == 0 else { return nil }
    defer { freeifaddrs(ifap) }
    var cur = ifap
    while let p = cur {
        let ifa = p.pointee
        if let sa = ifa.ifa_addr, sa.pointee.sa_family == UInt8(AF_INET) {
            let name = String(cString: ifa.ifa_name)
            if name.hasPrefix("en"), let data = ifa.ifa_data {
                let sin = sa.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                let mask = data.withMemoryRebound(to: sockaddr_in.self, capacity: 1) { $0.pointee }
                let ip = UInt32(bigEndian: sin.sin_addr.s_addr)
                let maskH = UInt32(bigEndian: mask.sin_addr.s_addr)
                return (ip & maskH, maskH.nonzeroBitCount, ipString(ip))
            }
        }
        cur = ifa.ifa_next
    }
    return nil
}

// Dispara o alerta de permissao "Rede Local" no boot.
// Sem ele o getifaddrs fica mascarado e o app nao ve o IP do Wi-Fi.
// O alerta so aparece quando o app GERA trafego local (DTS/Apple).
// Padrao triplo: NWBrowser bonjour + NetService.publish + broadcast UDP descartavel.
final class LocalNetworkPoke: NSObject, NetServiceBrowserDelegate, NetServiceDelegate {
    static let shared = LocalNetworkPoke()
    private let b = NetServiceBrowser()
    private var nwb: NWBrowser?
    private var svc: NetService?

    override init() {
        super.init()
        b.delegate = self
    }

    func poke() {
        b.stop()
        b.searchForServices(ofType: "_http._tcp.", inDomain: "")

        let params = NWParameters()
        params.includePeerToPeer = true
        let wb = NWBrowser(for: .bonjour(type: "_bonjour._tcp", domain: nil), using: params)
        wb.stateUpdateHandler = { state in
            if case .waiting(let err) = state {
                AppModel.shared.log("rede local: negada (\(err.localizedDescription))")
            }
        }
        wb.start(queue: .main)
        nwb = wb

        let s = NetService(domain: "local.", type: "_lnp._tcp.", name: "LocalNetworkPrivacy", port: 1100)
        s.schedule(in: .main, forMode: .common)
        s.delegate = self
        s.publish()
        svc = s

        Self.udpBroadcast()

        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
            guard let self else { return }
            self.nwb?.cancel(); self.nwb = nil
            self.svc?.stop(); self.svc = nil
            self.b.stop()
        }
    }

    func netServiceDidPublish(_ sender: NetService) {
        AppModel.shared.log("rede local: permissao ok")
    }

    private static func udpBroadcast() {
        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
        guard fd >= 0 else { return }
        defer { close(fd) }
        var on: Int32 = 1
        _ = withUnsafePointer(to: &on) {
            setsockopt(fd, SOL_SOCKET, SO_BROADCAST, $0, socklen_t(MemoryLayout<Int32>.size))
        }
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = UInt16(9999).bigEndian
        addr.sin_addr.s_addr = inet_addr("255.255.255.255")
        let msg: [UInt8] = Array("DA".utf8)
        _ = msg.withUnsafeBufferPointer { bp in
            withUnsafePointer(to: &addr) { ap in
                ap.withMemoryRebound(to: sockaddr.self, capacity: 1) { sp in
                    sendto(fd, bp.baseAddress, bp.count, 0, sp, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
    }
}
