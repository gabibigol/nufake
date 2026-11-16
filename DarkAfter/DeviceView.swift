import SwiftUI
import LocalAuthentication
import Foundation

func machineModel() -> String {
    var size = 0
    sysctlbyname("hw.machine", nil, &size, nil, 0)
    guard size > 0 else { return "desconhecido" }
    var buf = [CChar](repeating: 0, count: size)
    sysctlbyname("hw.machine", &buf, &size, nil, 0)
    return String(cString: buf)
}

struct DeviceView: View {
    @EnvironmentObject var model: AppModel
    @State private var imei: String = "lendo…"
    @State private var bio: String = "?"
    @State private var unlock: String = "?"
    @State private var reportURL: URL?

    private var storageText: String {
        guard let a = try? FileManager.default.attributesOfFileSystem(forPath: NSHomeDirectory()) else { return "?" }
        let total = (a[.systemSize] as? Int64) ?? 0
        let free = (a[.systemFreeSize] as? Int64) ?? 0
        return String(format: "%.1f GB livres / %.1f GB", Double(free) / 1_000_000_000, Double(total) / 1_000_000_000)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                CardView(title: "identidade do aparelho") {
                    info([
                        ("modelo", machineModel() + "  (" + UIDevice.current.model + ")"),
                        ("nome", UIDevice.current.name),
                        ("sistema", UIDevice.current.systemName + " " + UIDevice.current.systemVersion),
                        ("imei", imei),
                    ])
                }

                CardView(title: "hardware / energia") {
                    info([
                        ("bateria", model.batteryLevel >= 0
                            ? String(format: "%.0f%%%@", model.batteryLevel * 100, model.batteryCharging ? " (carregando)" : "")
                            : "sensor n/d"),
                        ("ram", String(format: "%.0f GB", Double(ProcessInfo.processInfo.physicalMemory) / 1_000_000_000)),
                        ("armazenamento", storageText),
                        ("ligado ha", String(format: "%.1f h", ProcessInfo.processInfo.systemUptime / 3600)),
                    ])
                }

                CardView(title: "seguranca") {
                    info([
                        ("biometria", bio),
                        ("desbloqueio local", unlock),
                        ("posicao atual", model.lastLat != nil
                            ? String(format: "%.6f, %.6f", model.lastLat!, model.lastLon!)
                            : "sem fix ainda (use o GPS logger)"),
                    ])
                }

                CardView(title: "feed de eventos") {
                    if model.events.isEmpty {
                        Text("[ nenhum evento ainda ]")
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundColor(.secondary)
                    } else {
                        ForEach(Array(model.events.prefix(25).enumerated()), id: \.offset) { _, e in
                            Text(e)
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundColor(.secondary)
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button("GERAR FICHA") { makeReport() }
                        .buttonStyle(.borderedProminent)
                    if let r = reportURL {
                        ShareLink(item: r) {
                            Label("compartilhar ficha", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                    }
                }
                .font(.system(size: 12, design: .monospaced))
            }
            .padding(14)
        }
        .cyber()
        .onAppear(perform: load)
    }

    private func info(_ data: [(String, String)]) -> some View {
        VStack(spacing: 5) {
            ForEach(Array(data.enumerated()), id: \.offset) { _, kv in
                HStack(alignment: .top) {
                    Text(kv.0)
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(.secondary)
                        .frame(width: 120, alignment: .leading)
                    Text(kv.1)
                        .font(.system(size: 12, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
            }
        }
    }

    private func load() {
        model.refreshBattery()
        if let cd = CDCellularData.currentCellularData {
            Task {
                if let id = await cd.cellularIdentifier {
                    imei = id
                } else {
                    imei = "indisponivel"
                }
            }
        }
        let ctx = LAContext()
        switch ctx.biometryType {
        case .face: bio = "Face ID"
        case .touch: bio = "Touch ID"
        case .none: bio = "nenhuma cadastrada"
        @unknown default: bio = "outro tipo"
        }
        do {
            let ok = try ctx.canEvaluatePolicy(.deviceOwnerAuthentication, localizedReason: nil)
            unlock = ok ? "senha/lock configurado e valido" : "nao configurado (verifique Ajustes)"
        } catch {
            unlock = "nao avaliavel"
        }
    }

    private func makeReport() {
        var s = "==== DARKAFTER — FICHA DO APARELHO ====\n"
        s += "gerado em: \(Date())\n\n"
        s += "modelo: \(machineModel()) (\(UIDevice.current.model))\n"
        s += "nome: \(UIDevice.current.name)\n"
        s += "sistema: \(UIDevice.current.systemName) \(UIDevice.current.systemVersion)\n"
        s += "imei: \(imei)\n"
        s += "bateria: \(model.batteryLevel >= 0 ? String(format: "%.0f%%", model.batteryLevel * 100) : "n/d")\n"
        s += "ram: \(ProcessInfo.processInfo.physicalMemory) bytes\n"
        s += "armazenamento: \(storageText)\n"
        s += "tempo ligado: \(ProcessInfo.processInfo.systemUptime / 3600) h\n"
        s += "biometria: \(bio)\n"
        s += "desbloqueio: \(unlock)\n"
        if let la = model.lastLat, let lo = model.lastLon {
            s += "ultima_posicao: \(la), \(lo)\n"
        }
        s += "\n---- eventos recentes ----\n"
        for e in Array(model.events.prefix(30)) {
            s += e + "\n"
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("darkef_ficha.txt")
        try? s.write(to: url, atomically: true, encoding: .utf8)
        reportURL = url
        model.log("ficha do aparelho gerada")
    }
}
