import SwiftUI
import UIKit
import Darwin

// MARK: - Engine de terminal: grid 80 col + subconjunto ANSI (CSI H/f/A/B/C/D/J/K/m, OSC ignora)
final class TermEngine {
    struct Cell {
        var ch: Character = " "
        var fg: Color?
        var bright = false
    }

    private(set) var rows: [[Cell]] = []
    private var cr = 0
    private var cc = 0
    private let cols = 80
    private let maxRows = 400
    private let lock = NSLock()

    private enum PState { case normal, esc, csi, osc }
    private var pstate: PState = .normal
    private var params: [Int] = []
    private var curParam = -1
    private var curFG: Color?
    private var curBright = false

    static let base16: [Color] = [
        0x000000, 0xFF5555, 0x55FF55, 0xFFFF55, 0x5599FF, 0xFF55FF, 0x55FFFF, 0xEAEAEA,
        0xAAAAAA, 0xFF8888, 0x88FF88, 0xFFFF88, 0x88BBFF, 0xFF88FF, 0x88FFFF, 0xFFFFFF
    ].map { Color(hex: $0) }

    static func c256(_ n: Int) -> Color {
        if n >= 0 && n < 16 { return base16[n] }
        if n < 232 {
            let i = n - 16
            let lv = [0x00, 0x5F, 0x87, 0xAF, 0xD7, 0xFF]
            let r = lv[i / 36], g = lv[(i / 6) % 6], b = lv[i % 6]
            return Color(hex: UInt32((r << 16) | (g << 8) | b))
        }
        let v = 8 + 7 * (n - 232)
        return Color(hex: UInt32((v << 16) | (v << 8) | v))
    }

    init() {
        rows.append(Array(repeating: Cell(), count: cols))
    }

    private func ensureRow() {
        while cr >= rows.count {
            rows.append(Array(repeating: Cell(), count: cols))
        }
        if rows.count > maxRows {
            rows.removeFirst(rows.count - maxRows)
            if cr > maxRows - 1 { cr = maxRows - 1 }
        }
    }

    private func put(_ c: Character) {
        if cc >= cols { cc = 0; cr += 1 }
        ensureRow()
        rows[cr][cc] = Cell(ch: c, fg: curFG, bright: curBright)
        cc += 1
    }

    func feed(_ bytes: [UInt8]) {
        lock.lock(); defer { lock.unlock() }
        for b in bytes {
            switch pstate {
            case .normal: stepNormal(b)
            case .esc: stepEsc(b)
            case .csi: stepCsi(b)
            case .osc:
                if b == 0x07 { pstate = .normal }
                else if b == 0x1B { pstate = .esc } // ST (ESC\) — trata ESC como fim
            }
        }
    }

    private func stepNormal(_ b: UInt8) {
        switch b {
        case 0x1B: pstate = .esc
        case 0x0D: cc = 0
        case 0x0A: cr += 1; ensureRow()
        case 0x08: if cc > 0 { cc -= 1 }
        case 0x09: cc = min(cols - 1, ((cc + 8) / 8) * 8)
        default:
            if b >= 0x20, let sc = Unicode.Scalar(b) { put(Character(sc)) }
        }
    }

    private func stepEsc(_ b: UInt8) {
        switch b {
        case 0x5B: pstate = .csi; params = []; curParam = -1
        case 0x5D: pstate = .osc
        default: pstate = .normal
        }
    }

    private func p(_ i: Int, _ def: Int) -> Int {
        guard i < params.count else { return def }
        return params[i] == 0 ? def : params[i]
    }

    private func stepCsi(_ b: UInt8) {
        if b >= 0x30 && b <= 0x39 {
            curParam = curParam < 0 ? Int(b - 0x30) : curParam * 10 + Int(b - 0x30)
        } else if b == 0x3B {
            params.append(curParam < 0 ? 0 : curParam)
            curParam = -1
        } else if b >= 0x40 && b <= 0x7E, let sc = Unicode.Scalar(b) {
            dispatchCsi(Character(sc))
            pstate = .normal
        }
    }

    private func blank(_ r: Int, _ from: Int, _ to: Int) {
        var row = &rows[r]
        for i in max(0, from)..<min(cols, to + 1) { row[i] = Cell() }
    }

    private func clearFromCursorToBottom() {
        blank(cr, cc, cols - 1)
        for r in (cr + 1)..<rows.count { blank(r, 0, cols - 1) }
    }

    private func clearTopThroughCursor() {
        for r in 0..<cr { blank(r, 0, cols - 1) }
        blank(cr, 0, cc)
    }

    private func dispatchCsi(_ fin: Character) {
        switch fin {
        case "H", "f":
            cr = max(0, p(0, 1) - 1); cc = max(0, p(1, 1) - 1); ensureRow()
        case "A": cr = max(0, cr - p(0, 1))
        case "B": cr += p(0, 1); ensureRow()
        case "C": cc = min(cols - 1, cc + p(0, 1))
        case "D": cc = max(0, cc - p(0, 1))
        case "J":
            switch p(0, 0) {
            case 0: clearFromCursorToBottom()
            case 1: clearTopThroughCursor()
            default: for r in 0..<rows.count { blank(r, 0, cols - 1) }; cr = 0; cc = 0
            }
        case "K":
            switch p(0, 0) {
            case 0: blank(cr, cc, cols - 1)
            case 1: blank(cr, 0, cc)
            default: blank(cr, 0, cols - 1)
            }
        case "m": applySGR()
        default: break
        }
    }

    private func applySGR() {
        let ps = params.isEmpty ? [0] : params
        var i = 0
        while i < ps.count {
            let v = ps[i]
            switch v {
            case 0: curFG = nil; curBright = false
            case 1: curBright = true
            case 22: curBright = false
            case 30...37: curFG = TermEngine.base16[v - 30]; curBright = false
            case 38:
                if i + 2 < ps.count, ps[i + 1] == 5 { curFG = TermEngine.c256(ps[i + 2]); i += 2 }
            case 39: curFG = nil
            case 90...97: curFG = TermEngine.base16[v - 90 + 8]; curBright = true
            default: break // fundo/itálico: ignorados (fundo do app já é escuro)
            }
            i += 1
        }
    }

    func clearAll() {
        lock.lock(); defer { lock.unlock() }
        for r in 0..<rows.count { blank(r, 0, cols - 1) }
        cr = 0; cc = 0
    }

    func snapshot(_ tail: Int) -> [AttributedString] {
        lock.lock(); defer { lock.unlock() }
        let start = max(0, rows.count - tail)
        return rows[start...].map { row -> AttributedString in
            var out = AttributedString()
            var i = 0
            while i < cols {
                let c = row[i]
                var j = i
                while j + 1 < cols && row[j + 1].ch == c.ch && row[j + 1].fg == c.fg && row[j + 1].bright == c.bright {
                    j += 1
                }
                let color = c.fg ?? (c.bright ? Color(hex: 0xFFFFFF) : Color(hex: 0xB8FFD0))
                var run = AttributedString(String(repeating: c.ch, count: j - i + 1))
                run.foregroundColor = color
                out += run
                i = j + 1
            }
            return out
        }
    }
}

// MARK: - SO embutido: extrai rootfs, spawn qemu-aarch64 em pty, lê o master
final class LinuxOS: ObservableObject {
    static let shared = LinuxOS()

    @Published var status = "aguardando"
    @Published var ready = false
    @Published var running = false
    @Published var display: [AttributedString] = []

    let engine = TermEngine()
    private var masterFD: Int32 = -1
    private var childPID: pid_t = -1
    private var readerQuit = false

    private var runDir: String {
        let base = NSSearchPathForDirectoriesInDomains(.applicationSupportDirectory, .userDomainMask, true).first ?? NSTemporaryDirectory()
        return base + "/darkafter-linux"
    }

    func ensureReady() {
        guard !ready else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            self.prepare()
        }
    }

    private func prepare() {
        do {
            let fm = FileManager.default
            try fm.createDirectory(atPath: runDir, withIntermediateDirectories: true)
            let marker = runDir + "/.ready"
            if !fm.fileExists(atPath: marker) {
                // 1) runtime (qemu-aarch64 + libs/) do bundle para o disco
                guard let rb = Bundle.main.url(forResource: "runtime", withExtension: "tar.gz", subdirectory: "linux") else {
                    set("ERRO: runtime.tar.gz ausente no app"); return
                }
                set("preparando QEMU…")
                let rcmd = "tar -xzf '\(rb.path)' -C '\(runDir)' >/dev/null 2>&1"
                let rproc = popen(rcmd, "r")
                if rproc == nil { set("ERRO: popen falhou"); return }
                let rrc = pclose(rproc)
                if rrc != 0 { set("ERRO: extracao runtime falhou (\(rrc))"); return }
                try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: runDir + "/qemu-aarch64")
                if let libFiles = try? fm.contentsOfDirectory(atPath: runDir + "/libs") {
                    for f in libFiles {
                        try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: runDir + "/libs/" + f)
                    }
                }
                // 2) rootfs Alpine do bundle
                guard let tb = Bundle.main.url(forResource: "rootfs", withExtension: "tar.gz", subdirectory: "linux") else {
                    set("ERRO: rootfs.tar.gz ausente no app"); return
                }
                set("descompactando Alpine…")
                let cmd = "tar -xzf '\(tb.path)' -C '\(runDir)' >/dev/null 2>&1"
                let proc = popen(cmd, "r")
                if proc == nil { set("ERRO: popen falhou"); return }
                let rc = pclose(proc)
                if rc != 0 { set("ERRO: extracao falhou (\(rc))"); return }
                try Data("ok".utf8).write(to: URL(fileURLWithPath: marker))
            }
            ready = true
            set("pronto")
        } catch {
            set("ERRO: \(error.localizedDescription)")
        }
    }

    private func set(_ s: String) {
        DispatchQueue.main.async {
            self.status = s
            self.display = self.engine.snapshot(200)
        }
    }

    private func refresh() {
        DispatchQueue.main.async {
            self.display = self.engine.snapshot(200)
        }
    }

    func start() {
        guard ready, masterFD < 0 else { return }
        var master: Int32 = 0
        let ws = winsize(ws_row: 40, ws_col: 80, ws_xpixel: 0, ws_ypixel: 0)
        let root = runDir
        let qpath = root + "/qemu-aarch64"
        readerQuit = false
        let pid = forkpty(&master, nil, nil, &ws)
        if pid < 0 { set("ERRO: forkpty"); return }
        if pid == 0 {
            // filho: entra no rootfs e sobe o ash via qemu
            _ = chdir(root)
            setenv("HOME", "/root", 1)
            setenv("PATH", "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin", 1)
            setenv("TERM", "xterm-256color", 1)
            setenv("PS1", "da:\\w\\$ ", 1)
            setenv("LC_ALL", "C", 1)
            let args = [qpath, "-L", root, "/bin/ash"]
            var cargs = args.map { strdup($0) }
            cargs.append(nil)
            _ = execv(qpath, &cargs)
            _exit(127)
        }
        masterFD = master
        childPID = pid
        running = true
        set("shell ativa — busybox ash")
        DispatchQueue.global(qos: .utility).async {
            let bufSize = 8192
            var buf = [UInt8](repeating: 0, count: bufSize)
            while !self.readerQuit {
                let n = read(self.masterFD, &buf, bufSize)
                if n > 0 {
                    self.engine.feed(Array(buf[0..<n]))
                    self.refresh()
                } else if n == 0 {
                    break
                } else if errno == EINTR {
                    continue
                } else {
                    break
                }
            }
            self.finish("shell encerrada")
        }
    }

    private func finish(_ s: String) {
        DispatchQueue.main.async {
            self.running = false
            self.masterFD = -1
            self.childPID = -1
            self.status = s
            var d = self.engine.snapshot(200)
            d.append(AttributedString("  (^fim^)"))
            self.display = d
        }
    }

    func stop() {
        readerQuit = true
        if childPID > 0 { kill(childPID, SIGKILL) }
        if masterFD >= 0 { close(masterFD) }
        masterFD = -1
        childPID = -1
        running = false
        set("shell encerrada")
    }

    func send(_ bytes: [UInt8]) {
        guard masterFD >= 0 else { return }
        let data = bytes
        var off = 0
        while off < data.count {
            let n = data.withUnsafeBytes { p -> Int in
                write(self.masterFD, p.baseAddress!.advanced(by: off), data.count - off)
            }
            if n <= 0 { break }
            off += n
        }
    }
}

// MARK: - Captura de teclado (teclado da tela; cada caractere vai pro pty)
struct InputCapture: UIViewRepresentable {
    var onText: (String) -> Void

    final class Coordinator: NSObject, UITextViewDelegate {
        var onText: (String) -> Void
        init(onText: @escaping (String) -> Void) { self.onText = onText }
        func textView(_ tv: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
            if !text.isEmpty { onText(text) }
            return false // texto nunca fica visivel no field — o pty faz o echo
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(onText: onText) }

    func makeUIView(context: Context) -> UITextView {
        let t = UITextView()
        t.backgroundColor = .clear
        t.textColor = .clear
        t.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        t.autocapitalizationType = .none
        t.autocorrectionType = .no
        t.smartInsertDeleteType = .no
        t.smartQuotesType = .no
        t.smartDashesType = .no
        t.spellCheckingType = .no
        t.keyboardType = .default
        t.returnKeyType = .go
        t.delegate = context.coordinator
        DispatchQueue.main.async { t.becomeFirstResponder() }
        return t
    }

    func updateUIView(_ uiView: UITextView, context: Context) {}
}

// MARK: - View da aba Terminal
struct TerminalView: View {
    @ObservedObject private var os = LinuxOS.shared
    @State private var ctrlOn = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            CardView(title: "terminal · alpine linux · qemu aarch64") {
                HStack(spacing: 8) {
                    Circle().fill(os.ready ? Color(hex: 0x39FF88) : Color.orange).frame(width: 7, height: 7)
                    Text(os.status)
                        .font(.system(size: 12, design: .monospaced))
                        .lineLimit(1)
                    Spacer()
                    if os.running {
                        miniBtn("Matar") { os.stop() }
                    } else {
                        miniBtn(os.ready ? "Iniciar shell" : "…") { os.start() }
                    }
                }
                Text("dica: no shell, apk add openssh-client da SSH completo; nc/wget/ping/jsh ja vem no busybox")
                    .font(.system(size: 10, design: .monospaced))
                    .foregroundColor(.gray.opacity(0.8))
            }

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(os.display.enumerated()), id: \.offset) { idx, line in
                            Text(line)
                                .font(.system(size: 12.5, design: .monospaced))
                                .id(idx)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                }
                .background(Color.black)
                .clipped()
                .onChange(of: os.display.count) { _ in
                    proxy.scrollTo(max(0, os.display.count - 1), anchor: .bottom)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0x39FF88).opacity(0.22), lineWidth: 1))

            HStack(spacing: 8) {
                miniBtn("ESC") { os.send([0x1B]) }
                miniBtn(ctrlOn ? "CTRL·ON" : "CTRL") { ctrlOn.toggle() }
                miniBtn("TAB") { os.send([0x09]) }
                miniBtn("↑") { os.send([0x1B, 0x5B, 0x41]) }
                miniBtn("↓") { os.send([0x1B, 0x5B, 0x42]) }
                miniBtn("←") { os.send([0x1B, 0x5B, 0x44]) }
                miniBtn("→") { os.send([0x1B, 0x5B, 0x43]) }
                miniBtn("LIMPAR") { os.engine.clearAll(); os.refreshNow() }
            }

            InputCapture(onText: handleText)
                .frame(height: 36)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color.black.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(Color(hex: 0x39FF88).opacity(0.35), lineWidth: 1))
                .overlay(alignment: .trailing) {
                    Text(ctrlOn ? "modo CTRL ativo" : "ENTER envia")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundColor(ctrlOn ? Color(hex: 0xFF5555) : .gray)
                        .padding(6)
                }
        }
        .padding(10)
        .cyber()
        .onAppear {
            os.ensureReady()
        }
        .onChange(of: os.ready) { r in
            if r { os.start() }
        }
    }

    private func handleText(_ s: String) {
        for ch in s {
            switch ch {
            case "\n", "\r": os.send([0x0D])
            case "\t": os.send([0x09])
            default:
                if let u = ch.asciiValue {
                    if ctrlOn, u >= 65, u <= 90 { os.send([u - 64]) }
                    else { os.send([u]) }
                }
            }
        }
    }

    private func miniBtn(_ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .padding(.horizontal, 9)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.6)))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(hex: 0x39FF88).opacity(0.3), lineWidth: 1))
                .foregroundColor(Color(hex: 0x39FF88))
        }
    }
}

// refresh publico p/ botao LIMPAR
extension LinuxOS {
    func refreshNow() {
        DispatchQueue.main.async {
            self.display = self.engine.snapshot(200)
        }
    }
}
