import SwiftUI
import Network

// MARK: - Servidor WebSocket (Network.framework)

final class WSServer: NSObject, ObservableObject {
    @Published var running = false
    @Published var clients = 0
    @Published var lastSent = ""
    @Published var stateText = "parado"
    @Published var port: UInt16 = 9777

    private var listener: NWListener?
    private var conns: [NWConnection] = []
    private var timer: Timer?

    override init() {
        super.init()
        if let p = UserDefaults.standard.object(forKey: "da_ws_port") as? Int {
            port = UInt16(p) ?? 9777
        }
    }

    func setPort(_ p: UInt16) {
        port = p
        UserDefaults.standard.set(Int(p), forKey: "da_ws_port")
    }

    func start() {
        stop()
        do {
            // iOS 26: protocolList sumiu; o stack de protocolos agora é defaultProtocolStack
            let params = NWParameters.tcp
            params.defaultProtocolStack.applicationProtocols.append(NWProtocolWebSocket.Options())
            let l = try NWListener(using: params, on: NWEndpoint.Port(rawValue: port)!)
            l.newConnectionHandler = { [weak self] conn in
                self?.accept(conn)
            }
            l.stateUpdateHandler = { [weak self] state in
                var ready = false
                var desc = "outro"
                switch state {
                case .waiting:
                    desc = "esperando"
                case .ready:
                    ready = true
                    desc = "pronto"
                case .failed:
                    desc = "falhou"
                case .cancelled:
                    desc = "cancelado"
                @unknown default:
                    break
                }
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    self.running = ready
                    self.stateText = "listener: \(desc)"
                }
            }
            l.start(queue: .main)
            listener = l
            timer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
                self?.broadcast()
            }
            AppModel.shared.log("painel: WS aberto na porta \(port)")
        } catch {
            stateText = "erro ao subir: \(error.localizedDescription)"
        }
    }

    func stop() {
        conns.forEach { c in
            c.stateUpdateHandler = nil
            c.cancel()
        }
        conns = []
        clients = 0
        listener?.cancel()
        listener = nil
        timer?.invalidate()
        timer = nil
        running = false
        stateText = "parado"
    }

    private func accept(_ conn: NWConnection) {
        conn.parameters.defaultProtocolStack.applicationProtocols.append(NWProtocolWebSocket.Options())
        conn.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled:
                self?.drop(conn)
            default:
                break
            }
        }
        conn.start(queue: .main)
        conns.append(conn)
        clients = conns.count
        AppModel.shared.log("painel: cliente conectado (total \(clients))")
        receiveLoop(conn)
    }

    private func drop(_ conn: NWConnection) {
        conns.removeAll { $0 === conn }
        clients = conns.count
    }

    private func receiveLoop(_ conn: NWConnection) {
        conn.receiveMessage { [weak self, weak conn] data, _, isComplete, err in
            guard let self = self, let conn = conn else { return }
            if let d = data, let s = String(data: d, encoding: .utf8) {
                AppModel.shared.log("painel <- \(String(s.prefix(80)))")
            }
            if !isComplete && err == nil {
                self.receiveLoop(conn)
            } else {
                self.drop(conn)
            }
        }
    }

    func broadcast() {
        guard !conns.isEmpty else { return }
        let m = AppModel.shared
        let obj: [String: Any] = [
            "t": Int(Date().timeIntervalSince1970),
            "bateria": m.batteryLevel >= 0 ? Int(m.batteryLevel * 100) : -1,
            "carregando": m.batteryCharging,
            "lat": m.lastLat ?? -999.0,
            "lon": m.lastLon ?? -999.0,
            "up_h": ProcessInfo.processInfo.systemUptime / 3600.0,
            "ios": UIDevice.current.systemVersion,
            "eventos": Array(m.events.prefix(5)),
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: obj) else { return }
        lastSent = String(data: data, encoding: .utf8) ?? ""
        for c in conns {
            c.send(content: data, contentContext: .finalMessage, completion: .idempotent)
        }
    }
}

// MARK: - View

struct RemotePanelView: View {
    @StateObject private var srv = WSServer()
    @State private var on = false

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                CardView(title: "servidor websocket") {
                    HStack {
                        Button(on ? "DERRUBAR SERVIDOR" : "SUBIR SERVIDOR") {
                            on.toggle()
                            if on { srv.start() } else { srv.stop() }
                        }
                        .buttonStyle(.borderedProminent)
                        Text("clientes: \(srv.clients)")
                            .font(.system(size: 11, design: .monospaced))
                    }
                    Stepper("porta \(srv.port)", value: Binding(
                        get: { srv.port },
                        set: { srv.setPort($0) }
                    ), in: 1024...65535, step: 1)
                        .font(.system(size: 11, design: .monospaced))
                    Text(srv.stateText)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                }

                CardView(title: "como abrir no pc") {
                    Text("1) celular e pc na mesma wi-fi\n2) abra o arquivo panel.html no navegador do pc\n3) digite: ws://" + (interfaceIPv4()?.selfIP ?? "IP_DO_CELULAR") + ":\(srv.port)\n4) telemetria chega a cada 5 s (bateria, posicao, eventos)")
                        .font(.system(size: 11, design: .monospaced))
                        .textSelection(.enabled)
                }

                CardView(title: "ultimo pacote enviado") {
                    if srv.lastSent.isEmpty {
                        Text("[ nenhum ainda ]")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                    } else {
                        Text(srv.lastSent)
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundColor(.secondary)
                            .lineLimit(8)
                            .textSelection(.enabled)
                    }
                }

                Text("os dados vão em texto puro — não exponha essa porta em rede pública.")
                    .font(.system(size: 9, design: .monospaced))
                    .foregroundColor(.orange)
            }
            .padding(14)
        }
        .cyber()
    }
}
