import SwiftUI
import CoreBluetooth
import NearbyInteraction
import CoreNFC

// MARK: - Bluetooth LE

struct BLEEntry: Identifiable {
    let id: UUID
    var name: String
    var rssi: Int
    var services: [String]
}

final class BLEManager: NSObject, ObservableObject {
    @Published var devices: [BLEEntry] = []
    @Published var status = "inicializando…"
    private var central: CBCentralManager!

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    func scan(on: Bool) {
        guard central.state == .poweredOn else {
            status = "ligue o Bluetooth (Ajustes → Bluetooth)"
            return
        }
        if on {
            central.scanForPeripherals(withServices: nil,
                                       options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
            status = "escaneando…"
        } else {
            central.stopScan()
            status = "parado (\(devices.count) vistos)"
        }
    }

    func inspect(_ entry: BLEEntry) {
        guard central.state == .poweredOn else { return }
        guard let p = central.retrievePeripherals(withIdentifiers: [entry.id]).first else {
            status = "periférico fora de alcance"
            return
        }
        p.delegate = self
        status = "conectando em \(entry.name)…"
        central.connect(p, options: nil)
    }

    func stop() {
        central.stopScan()
    }

    static func knownName(_ u: String) -> String {
        switch u.uppercased().replacingOccurrences(of: "-", with: "") {
        case "1800": return "Generic"
        case "180A": return "Bateria"
        case "180F": return "Transf"
        case "1810": return "Pulso"
        case "1812": return "Temp"
        case "181D": return "Ciclo"
        case "181E": return "Corpo"
        case "180C": return "Telemetria"
        case "180D": return "HumInterface"
        case "180E": return "LinkLoss"
        default: return String(u.uppercased().replacingOccurrences(of: "-", with: "").prefix(4))
        }
    }
}

extension BLEManager: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ c: CBCentralManager) {
        switch c.state {
        case .poweredOn: status = "BLE pronto"
        case .poweredOff: status = "BLE desligado no sistema"
        case .resetting: status = "BLE reiniciando…"
        case .unauthorized: status = "permissão BLE negada (Ajustes → Privacidade → Bluetooth)"
        case .unsupported: status = "BLE sem suporte"
        default: status = "estado BLE: \(c.state.rawValue)"
        }
    }

    func centralManager(_ c: CBCentralManager, didDiscover p: CBPeripheral,
                       advertisementData: [String: Any], rssi RSSI: NSNumber) {
        let advName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let name = p.name ?? advName ?? "sem-nome"
        let uuids = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID])?.map { $0.uuidString } ?? []
        let r = Int(RSSI.int16Value)
        if let ix = devices.firstIndex(where: { $0.id == p.identifier }) {
            devices[ix].rssi = r
            if !uuids.isEmpty { devices[ix].services = uuids.map(Self.knownName) }
            if let n = advName, devices[ix].name == "sem-nome" { devices[ix].name = n }
        } else {
            devices.insert(BLEEntry(id: p.identifier, name: name, rssi: r,
                                    services: uuids.map(Self.knownName)), at: 0)
        }
        if devices.count > 120 { devices = Array(devices.prefix(120)) }
    }

    func centralManager(_ c: CBCentralManager, didConnect p: CBPeripheral) {
        status = "conectado: \(p.name ?? "disp") — lendo serviços"
        p.discoverServices(nil)
    }

    func centralManager(_ c: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        if let e = error { status = "desconectado: \(e.localizedDescription)" }
    }

    func centralManager(_ c: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        status = "falha: \(error?.localizedDescription ?? "?")"
    }
}

extension BLEManager: CBPeripheralDelegate {
    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        guard let svs = p.services, !svs.isEmpty else {
            status = "sem serviços primários expostos"
            return
        }
        let names = svs.compactMap { BLEManager.knownName($0.uuid.uuidString) }
        if let ix = devices.firstIndex(where: { $0.id == p.identifier }) {
            devices[ix].services = names
        }
        status = "serviços: " + names.joined(separator: " · ")
    }
}

// MARK: - Radar UWB (chip U2)

struct UWPoint: Identifiable {
    let id = UUID()
    let meters: Double
    let deg: Double
}

final class UWRadar: NSObject, ObservableObject {
    @Published var points: [UWPoint] = []
    @Published var status = "parado"
    // iOS 26 (Xcode 26): a Apple removeu a API de âncoras do NearbyInteraction
    // (NINearbyInteractant/NIAncorDiscoveryConfiguration) e redesenhou o framework
    // em torno de NISession/ranging. O radar volta na v2 com a API nova.
    func start() {
        stop()
        status = "API nova do iOS 26 (NISession) — módulo volta na v2"
    }

    func stop() {
        points = []
        status = "parado"
    }
}

// MARK: - NFC

final class NFCController: NSObject, ObservableObject, NFCNDEFReaderSessionDelegate {
    @Published var lines: [String] = []
    @Published var busy = false
    var writeToTap = "https://pay.example/x"
    private var session: NFCNDEFReaderSession?
    private var writingMode = false
    private var handled = false

    private func add(_ s: String) {
        lines.insert(s, at: 0)
        if lines.count > 80 { lines = Array(lines.prefix(80)) }
    }

    func start(writeMode: Bool) {
        guard !busy else { return }
        // iOS 26: loadingAvailable/readingAvailable fora do SDK; sem NFC a sessão invalida e o handler mostra o erro
        busy = true
        writingMode = writeMode
        handled = false
        guard let s = NFCNDEFReaderSession(delegate: self, queue: .main, invalidateAfterFirstRead: false)
            as NFCNDEFReaderSession? else {
            add("não consegui abrir a sessão NFC")
            busy = false
            return
        }
        s.alertMessage = writeMode ? "Toque no cartão novo contra o topo" : "Aproxime a tag do topo do celular"
        session = s
        s.begin()
    }

    func cancel() {
        session?.invalidate()
        session = nil
        busy = false
    }

    func readerSessionDidBecomeActive(_ session: NFCNDEFReaderSession) {
        add("sessão ativa — aguardando tag")
    }

    func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        busy = false
        add("sessão encerrada (\(error.localizedDescription))")
    }

    // iOS 26: nova exigência do delegate — o sistema entrega os NDEFs direto durante o polling
    func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {
        guard !handled, !writingMode else { return }
        handled = true
        add("NDEF detectada (leitura direta)")
        var n = 0
        for m in messages {
            for r in m.records {
                n += 1
                let tipoTxt: String
                if let ty = r.type {
                    tipoTxt = String(data: ty, encoding: .utf8) ?? ty.map { String(format: "%02X", $0) }.joined(separator: " ")
                } else {
                    tipoTxt = "?"
                }
                self.add("rec#\(n) tipo=\(tipoTxt) len=\(r.payload?.count ?? 0)")
                if let p = r.payload, !p.isEmpty {
                    self.add(p.prefix(80).map { String(format: "%02X", $0) }.joined(separator: " "))
                }
            }
        }
        if n == 0 { add("nenhum registro NDEF") }
        session.invalidate()
    }

    func readerSession(_ session: NFCNDEFReaderSession, didDetect tags: [any NFCNDEFTag]) {
        guard !handled, let t = tags.first else { return }
        handled = true
        add("tag NDEF detectada")
        session.connect(to: t) { [weak self] cerr in
            guard let self = self else { return }
            if let e = cerr {
                self.add("conexao falhou (\(e.localizedDescription))")
                session.invalidate()
                return
            }
            if self.writingMode {
                let data = self.writeToTap.data(using: .utf8) ?? Data()
                let rec = NFCNDEFPayload(format: .NFCWellKnown, type: Data([0x54]), identifier: Data(), payload: data)
                t.writeNDEF(NFCNDEFMessage(records: [rec])) { werr in
                    if let e = werr {
                        self.add("escrita falhou (\(e.localizedDescription))")
                    } else {
                        self.add("GRAVADO no cartão ✔")
                    }
                    session.invalidate()
                }
            } else {
                t.readNDEF { msg, rerr in
                    if let e = rerr {
                        self.add("leitura falhou (\(e.localizedDescription))")
                    } else if let m = msg, !m.records.isEmpty {
                        var n = 0
                        for r in m.records {
                            n += 1
                            let tipoTxt: String
                            if let ty = r.type {
                                tipoTxt = String(data: ty, encoding: .utf8) ?? ty.map { String(format: "%02X", $0) }.joined(separator: " ")
                            } else {
                                tipoTxt = "?"
                            }
                            self.add("rec#\(n) tipo=\(tipoTxt) len=\(r.payload?.count ?? 0)")
                            if let p = r.payload, !p.isEmpty {
                                self.add(p.prefix(80).map { String(format: "%02X", $0) }.joined(separator: " "))
                            }
                        }
                    } else {
                        self.add("tag NDEF vazia")
                    }
                    session.invalidate()
                }
            }
        }
    }
}

// MARK: - View

func compassArrow(_ deg: Double) -> String {
    let n = (deg + 360).truncatingRemainder(dividingBy: 360.0)
    let idx = Int(n / 45.0) % 8
    return ["↑", "↗", "→", "↘", "↓", "↙", "←", "↖"][idx]
}

struct RadioView: View {
    @StateObject private var ble = BLEManager()
    @StateObject private var uwb = UWRadar()
    @StateObject private var nfc = NFCController()
    @EnvironmentObject var model: AppModel
    @State private var scanning = false
    @State private var uwbOn = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                CardView(title: "bluetooth le — scanner") {
                    HStack {
                        Button(scanning ? "PARAR" : "ESCANEAR") {
                            scanning.toggle()
                            ble.scan(on: scanning)
                        }
                        .buttonStyle(.borderedProminent)
                        Text(ble.status)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    ForEach(ble.devices) { d in
                        HStack(spacing: 6) {
                            Image(systemName: d.rssi > -60 ? "antenna.radiowaves.left.and.right" : "dot.radiowaves.up.forward")
                                .font(.caption2)
                            VStack(alignment: .leading, spacing: 1) {
                                Text(d.name)
                                    .font(.system(size: 12, design: .monospaced))
                                    .lineLimit(1)
                                if !d.services.isEmpty {
                                    Text(d.services.joined(separator: " · "))
                                        .font(.system(size: 9, design: .monospaced))
                                        .foregroundColor(.secondary)
                                        .lineLimit(1)
                                }
                            }
                            Spacer()
                            Text("\(d.rssi)")
                                .font(.system(size: 10, design: .monospaced))
                        }
                        .contentShape(Rectangle())
                        .onTapGesture {
                            ble.inspect(d)
                            model.log("BLE: inspecionando \(d.name) [\(d.rssi) dBm]")
                        }
                    }
                    if ble.devices.isEmpty {
                        Text("[ nada visto ainda — toque em ESCANEAR e ande devagar ]")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    Text("tocar num dispositivo tenta conectar e lê os serviços expostos")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundColor(.secondary)
                }

                CardView(title: "radar uwb (chip u2)") {
                    HStack {
                        Button(uwbOn ? "DESLIGAR" : "LIGAR") {
                            uwbOn.toggle()
                            if uwbOn { uwb.start() } else { uwb.stop() }
                        }
                        .buttonStyle(.borderedProminent)
                        Text(uwb.status)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                            .lineLimit(1)
                    }
                    if let best = uwb.points.min(by: { $0.meters < $1.meters }) {
                        HStack(spacing: 12) {
                            Text(String(format: "%.2f m", best.meters))
                                .font(.system(size: 30, weight: .bold, design: .monospaced))
                            Text("\(compassArrow(best.deg)) \(String(format: "%.0f°", best.deg))")
                                .font(.system(size: 20, design: .monospaced))
                                .foregroundColor(.orange)
                        }
                    } else {
                        Text(uwbOn ? "[ procurando âncora… ]" : "[ radar desligado ]")
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    Text("iOS 26 mudou o NearbyInteraction (NISession) — o radar de âncoras U2 volta na v2. o scanner BLE continua acima.")
                        .font(.system(size: 9, design: .monospaced))
                        .foregroundColor(.secondary)
                }

                CardView(title: "nfc — leitor / gravador") {
                    TextField("conteúdo p/ gravar (URL, texto…)", text: $nfc.writeToTap)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11, design: .monospaced))
                    HStack {
                        Button("LER TAG") {
                            nfc.start(writeMode: false)
                            model.log("NFC: leitura iniciada")
                        }
                        .buttonStyle(.borderedProminent)
                        Button("GRAVAR EM CARTÃO") {
                            nfc.start(writeMode: true)
                        }
                        .buttonStyle(.bordered)
                    }
                    if nfc.lines.isEmpty {
                        Text("[ log vazio ]")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(Array(nfc.lines.prefix(14).enumerated()), id: \.offset) { _, l in
                            Text(l)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.secondary)
                                .textSelection(.enabled)
                        }
                    }
                }
            }
            .padding(14)
        }
        .cyber()
        .onDisappear {
            scanning = false
            ble.stop()
            uwbOn = false
            uwb.stop()
            nfc.cancel()
        }
    }
}
