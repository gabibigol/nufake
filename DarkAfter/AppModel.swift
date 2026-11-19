import SwiftUI
import Combine
import Darwin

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

// Dispara o alerta de permissao "Rede Local" no primeiro boot.
// Sem ele, o getifaddrs fica mascarado e o app nao ve o IP do Wi-Fi.
final class LocalNetworkPoke: NSObject, NetServiceBrowserDelegate {
    static let shared = LocalNetworkPoke()
    private let b = NetServiceBrowser()

    override init() {
        super.init()
        b.delegate = self
    }

    func poke() {
        b.stop()
        b.searchForServices(ofType: "_http._tcp.", inDomain: "")
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak b] in
            b?.stop()
        }
    }
}
