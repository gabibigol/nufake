import SwiftUI

// Cartão de seção no estilo console hacker
struct CardView<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(size: 12, weight: .semibold, design: .monospaced))
                .textCase(.uppercase)
                .foregroundColor(Color(hex: 0x39FF88))
            content()
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0x39FF88).opacity(0.22), lineWidth: 1))
    }
}

struct CyberBackground: ViewModifier {
    func body(content: Content) -> some View {
        content.background(Color(hex: 0x0B0F14).ignoresSafeArea())
    }
}

extension View {
    func cyber() -> some View { modifier(CyberBackground()) }
}

struct ContentView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        TabView {
            RadioView()
                .tabItem { Label("Rádio", systemImage: "dot.radiowaves.left.and.right") }
            LANView()
                .tabItem { Label("Rede", systemImage: "network") }
            SensorsView()
                .tabItem { Label("Sensores", systemImage: "waveform.path.ecg") }
            DeviceView()
                .tabItem { Label("Aparelho", systemImage: "cpu") }
            RemotePanelView()
                .tabItem { Label("Painel", systemImage: "square.split.2x1") }
            TerminalView()
                .tabItem { Label("Terminal", systemImage: "terminal") }
        }
        .tint(Color(hex: 0x39FF88))
    }
}
