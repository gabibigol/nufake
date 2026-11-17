import SwiftUI
import CoreMotion
import CoreLocation
import UserNotifications

// MARK: - Detector de toque / vibração

final class MotionDetector: NSObject, ObservableObject {
    @Published var armed = false
    @Published var live: Double = 0
    @Published var lastHit: Date?
    var threshold: Double = 0.3 {
        didSet { UserDefaults.standard.set(threshold, forKey: "da_touch_threshold") }
    }
    private let motion = CMMotionManager()
    private var lastFire: Date = .distantPast

    override init() {
        super.init()
        threshold = UserDefaults.standard.object(forKey: "da_touch_threshold") as? Double ?? 0.3
    }

    func setArmed(_ on: Bool) {
        armed = on
        if on {
            motion.deviceMotionUpdateInterval = 0.05
            motion.startDeviceMotionUpdates(to: .main) { [weak self] dm, _ in
                guard let self = self, let dm = dm, self.armed else { return }
                let a = dm.userAcceleration
                let m = (a.x * a.x + a.y * a.y + a.z * a.z).squareRoot()
                self.live = m
                if m >= self.threshold, Date().timeIntervalSince(self.lastFire) > 1.5 {
                    self.lastFire = Date()
                    self.lastHit = Date()
                    AppModel.shared.log(String(format: "TOQUE/VIBRAO %.2f g", m))
                    UINotificationFeedbackGenerator().notificationOccurred(.warning)
                }
            }
        } else {
            motion.stopDeviceMotionUpdates()
            live = 0
        }
    }
}

// MARK: - GPS logger (CSV persistente)

final class GPSLogger: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var status = "aguardando"
    @Published var lat: Double?
    @Published var lon: Double?
    @Published var speedKmh: Double?
    @Published var points = 0
    private let lm = CLLocationManager()

    lazy var csvURL: URL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("gps_log.csv")

    override init() {
        super.init()
        lm.delegate = self
        lm.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        lm.distanceFilter = 3
        lm.activityType = .otherNavigation
        lm.allowsBackgroundLocationUpdates = true
        if let d = try? String(contentsOf: csvURL, encoding: .utf8), !d.isEmpty {
            points = d.split(separator: "\n", omittingEmptySubsequences: true).count - 1
            if points < 0 { points = 0 }
        } else {
            points = 0
            try? "ts,lat,lon,alt_m,vel_kmh\n".write(to: csvURL, atomically: true, encoding: .utf8)
        }
    }

    func toggle(_ on: Bool) {
        if on {
            lm.requestWhenInUseAuthorization()
            lm.startUpdatingLocation()
            status = "registrando…"
        } else {
            lm.stopUpdatingLocation()
            status = "pausado — \(points) pontos salvos"
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard let l = locs.last else { return }
        lat = l.coordinate.latitude
        lon = l.coordinate.longitude
        speedKmh = max(0, l.speed) * 3.6
        AppModel.shared.lastLat = l.coordinate.latitude
        AppModel.shared.lastLon = l.coordinate.longitude
        let line = "\(Int(l.timestamp.timeIntervalSince1970)),\(l.coordinate.latitude),\(l.coordinate.longitude),\(l.altitude),\(max(0, l.speed) * 3.6)\n"
        if let data = line.data(using: .utf8), let h = try? FileHandle(forWritingTo: csvURL) {
            h.seekToEndOfFile()
            h.write(data)
            try? h.close()
            points += 1
        }
    }
}

// MARK: - Geofence

final class GeoFence: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var on = false
    @Published var status = "desligado"
    @Published var radius: Double = 100 {
        didSet { UserDefaults.standard.set(radius, forKey: "da_geofence_radius") }
    }
    private let lm = CLLocationManager()
    private var madeRegion = false

    override init() {
        super.init()
        radius = UserDefaults.standard.object(forKey: "da_geofence_radius") as? Double ?? 100
        lm.delegate = self
    }

    func setOn(_ on: Bool) {
        self.on = on
        if on {
            lm.requestAlwaysAuthorization()
            status = "buscando fix para criar o perímetro…"
            lm.startUpdatingLocation()
        } else {
            madeRegion = false
            lm.stopMonitoring(for: CLCircularRegion(center: CLLocationCoordinate2D(latitude: 0, longitude: 0), radius: 0, identifier: "da.fence"))
            lm.stopUpdatingLocation()
            status = "desligado"
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locs: [CLLocation]) {
        guard on, let l = locs.last else { return }
        lm.stopUpdatingLocation()
        guard !madeRegion else { return }
        madeRegion = true
        let r = CLCircularRegion(center: l.coordinate, radius: radius, identifier: "da.fence")
        r.notifyOnEntry = true
        r.notifyOnExit = true
        lm.startMonitoring(for: r)
        status = "vigilando raio de \(Int(radius)) m"
    }

    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        AppModel.shared.log("GEOFENCE: entrou na area")
        push("voce entrou na area vigiada")
    }

    func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        AppModel.shared.log("GEOFENCE: saiu da area")
        push("voce saiu da area vigiada")
    }

    func locationManager(_ manager: CLLocationManager, monitoringDidFailFor region: CLRegion?, withError error: Error) {
        status = "monitor: \(error.localizedDescription)"
    }

    private func push(_ body: String) {
        let c = UNMutableNotificationContent()
        c.title = "DARKAFTER"
        c.body = body
        c.sound = .default
        UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: c, trigger: nil))
    }
}

// MARK: - View

struct SensorsView: View {
    @StateObject private var motion = MotionDetector()
    @StateObject private var gps = GPSLogger()
    @StateObject private var fence = GeoFence()
    @EnvironmentObject var model: AppModel
    @State private var gpsOn = false
    @State private var fenceOn = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                CardView(title: "detector de toque / vibracao") {
                    Gauge(value: min(motion.live, 1.0), in: 0...1.0) {
                        Text("aceleracao")
                    } currentValueLabel: {
                        Text(String(format: "%.2f g", motion.live))
                    }
                    .gaugeStyle(.accessoryLinear)
                    HStack {
                        Text("limiar \(String(format: "%.2f", motion.threshold)) g")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                        Spacer()
                        if let hit = motion.lastHit {
                            Text("ultimo: \(hit.formatted(date: .omitted, time: .standard))")
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(Color(hex: 0x39FF88))
                        }
                    }
                    Slider(value: $motion.threshold, in: 0.1...1.5, step: 0.05)
                    Toggle("monitorar (cale o limiar com o aparelho parado)", isOn: $motion.armed)
                        .font(.system(size: 12, design: .monospaced))
                        .tint(Color(hex: 0x39FF88))
                        .onChange(of: motion.armed) { v in
                            motion.setArmed(v)
                            model.log("detector de toque: \(v ? "LIGADO" : "desligado")")
                        }
                }

                CardView(title: "gps logger") {
                    HStack {
                        Text(gps.status)
                            .font(.system(size: 11, design: .monospaced))
                            .lineLimit(1)
                        Spacer()
                        Button(gpsOn ? "PAUSAR" : "INICIAR") {
                            gpsOn.toggle()
                            gps.toggle(gpsOn)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    if let la = gps.lat, let lo = gps.lon {
                        Text(String(format: "%.6f, %.6f", la, lo))
                            .font(.system(size: 12, design: .monospaced))
                            .textSelection(.enabled)
                    }
                    HStack {
                        Text(gps.speedKmh.map { String(format: "%.1f km/h", $0) } ?? "—")
                        Spacer()
                        Text("\(gps.points) pontos no CSV")
                        Spacer()
                        if gps.points > 1 {
                            ShareLink(item: gps.csvURL) {
                                Image(systemName: "square.and.arrow.up")
                            }
                        }
                    }
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(.secondary)
                    Text("o historico acumula em Documents/gps_log.csv mesmo fechando o app (deixe pausado depois de usar).")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundColor(.secondary)
                }

                CardView(title: "geofence (perimetro)") {
                    Button(fenceOn ? "DESLIGAR PERIMETRO" : "LIGAR NA MINHA POSICAO ATUAL") {
                        fenceOn.toggle()
                        fence.setOn(fenceOn)
                    }
                    .buttonStyle(.borderedProminent)
                    Slider(value: $fence.radius, in: 50...1000, step: 25)
                    Text("raio: \(Int(fence.radius)) m — vale ao ligar. avisa por notificacao ao entrar/sair.")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                    Text(fence.status)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.orange)
                }

                CardView(title: "eventos recentes") {
                    if model.events.isEmpty {
                        Text("[ vazio ]")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(Array(model.events.prefix(10).enumerated()), id: \.offset) { _, e in
                            Text(e)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }
                }
            }
            .padding(14)
        }
        .cyber()
        .onAppear {
            UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in }
        }
        .onDisappear {
            fence.setOn(false)
        }
    }
}
