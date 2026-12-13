import SwiftUI
import LocalAuthentication

@main
struct NuFakeApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

enum Rota: Hashable {
    case cartoes
    case areaPix
    case editar
    case historico
    case caixinhas
    case chaves
    case limites
    case pagar
    case comprovante(UUID)
}

// MARK: - Raiz: login → gate de Face ID → app

struct RootView: View {
    @StateObject private var store = Store.shared
    @State private var tab: NuTab = .diaADia
    @State private var path = NavigationPath()
    @State private var bloqueado = true
    @State private var voltouDeFundo = false
    @Environment(\.scenePhase) private var fase

    var body: some View {
        Group {
            if !store.logado {
                LoginView()
            } else if store.faceIdAtivo && bloqueado {
                SplashGate {
                    withAnimation(.easeInOut(duration: 0.25)) { bloqueado = false }
                }
            } else {
                NavigationStack(path: $path) {
                    ZStack(alignment: .bottom) {
                        Group {
                            switch tab {
                            case .diaADia: HomeView(tab: $tab)
                            case .cobrancas: CobrancasView()
                            case .gestao: GestaoView()
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                        FloatingNav(selecao: $tab)
                            .padding(.bottom, 10)
                    }
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: Rota.self) { r in
                        switch r {
                        case .cartoes: CartoesView()
                        case .areaPix: AreaPixView()
                        case .editar: EditarView()
                        case .historico: HistoricoView(path: $path)
                        case .caixinhas: CaixinhasView()
                        case .chaves: ChavesView()
                        case .limites: LimitesView()
                        case .pagar: TransferirView()
                        case .comprovante(let id):
                            if let c = store.comprovantes.first(where: { $0.id == id }) {
                                ComprovanteView(comprovante: c)
                            } else {
                                HistoricoView(path: $path)
                            }
                        }
                    }
                }
            }
        }
        .onChange(of: fase) { nova in
            switch nova {
            case .background, .inactive:
                voltouDeFundo = true
            case .active:
                if voltouDeFundo {
                    voltouDeFundo = false
                    if store.faceIdAtivo && store.logado { bloqueado = true }
                }
            @unknown default:
                break
            }
        }
    }
}

// MARK: - Splash roxa + gate biométrico (Proteção de Acesso ao App)

struct SplashGate: View {
    let onUnlock: () -> Void
    @State private var mostrarPin = false
    @State private var falha = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Nu.roxo, Nu.roxoEscuro], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 18) {
                Spacer()
                RoundedRectangle(cornerRadius: 28)
                    .fill(Color.white)
                    .frame(width: 96, height: 96)
                    .overlay(Text("nu").font(.system(size: 44, weight: .heavy)).foregroundColor(Nu.roxo))
                    .shadow(color: .black.opacity(0.25), radius: 16, y: 6)
                Text("NuFake")
                    .font(.system(size: 26, weight: .heavy))
                    .foregroundColor(.white)
                if mostrarPin {
                    Text("Senha de 4 dígitos")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.white.opacity(0.9))
                    PinPad { ok in
                        if ok { onUnlock() } else { falha = true }
                    }
                    .frame(maxWidth: 300)
                    if falha {
                        Text("Senha incorreta — tenta de novo")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.yellow)
                    }
                } else {
                    ProgressView().tint(.white)
                    Button("Usar a senha de 4 dígitos") { mostrarPin = true }
                        .font(.system(size: 13))
                        .foregroundColor(.white.opacity(0.85))
                }
                Spacer()
                Text("Proteção de Acesso ao App · como no Nubank")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.6))
                    .padding(.bottom, 24)
            }
        }
        .onAppear { autenticar() }
    }

    private func autenticar() {
        let ctx = LAContext()
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err) else {
            mostrarPin = true // sem Face ID (simulador/iPhone SE) → cai na senha
            return
        }
        ctx.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                           localizedReason: "Abra o NuFake com o Face ID") { ok, _ in
            DispatchQueue.main.async {
                if ok { onUnlock() } else { mostrarPin = true }
            }
        }
    }
}

// MARK: - Teclado de 4 dígitos (senha eletrônica)

struct PinPad: View {
    var tint: Color = .white
    var circle: Color = Color.white.opacity(0.14)
    let onComplete: (Bool) -> Void
    @State private var digitos = ""

    var body: some View {
        VStack(spacing: 20) {
            HStack(spacing: 16) {
                ForEach(0..<4, id: \.self) { i in
                    Circle()
                        .fill(tint.opacity(digitos.count > i ? 1 : 0.3))
                        .frame(width: 14, height: 14)
                }
            }
            VStack(spacing: 10) {
                ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["⌫", "0", ""]], id: \.self) { linha in
                    HStack(spacing: 12) {
                        ForEach(linha, id: \.self) { tecla in
                            if tecla.isEmpty {
                                Color.clear.frame(width: 68, height: 68)
                            } else {
                                Button { teclar(tecla) } label: {
                                    Text(tecla)
                                        .font(.system(size: 22, weight: .semibold))
                                        .foregroundColor(tint)
                                        .frame(width: 68, height: 68)
                                        .background(Circle().fill(circle))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
        }
    }

    private func teclar(_ t: String) {
        if t == "⌫" {
            if !digitos.isEmpty { digitos.removeLast() }
            return
        }
        if digitos.count == 4 { return }
        digitos.append(t)
        if digitos.count == 4 {
            let ok = digitos == Store.shared.pin
            if ok {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { onComplete(true) }
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                    digitos = ""
                    onComplete(false)
                }
            }
        }
    }
}

// MARK: - Login falso

struct LoginView: View {
    @StateObject private var store = Store.shared
    @State private var email = ""
    @State private var senha = ""
    @State private var erro: String? = nil

    var body: some View {
        ZStack {
            LinearGradient(colors: [Nu.roxo, Nu.roxoEscuro], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 18) {
                Spacer()
                RoundedRectangle(cornerRadius: 28)
                    .fill(Color.white)
                    .frame(width: 96, height: 96)
                    .overlay(Text("nu").font(.system(size: 44, weight: .heavy)).foregroundColor(Nu.roxo))
                    .shadow(color: .black.opacity(0.25), radius: 16, y: 6)
                Text("NuFake")
                    .font(.system(size: 34, weight: .heavy))
                    .foregroundColor(.white)
                Text("O Nubank falso — emita comprovantes reais de um dinheiro imaginário")
                    .font(.system(size: 14))
                    .foregroundColor(.white.opacity(0.85))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                VStack(spacing: 12) {
                    TextField("Seu e-mail", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
                    SecureField("Sua senha (qualquer uma vale)", text: $senha)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 12).fill(Color.white))
                    if let erro = erro {
                        Text(erro).font(.system(size: 12, weight: .semibold)).foregroundColor(.yellow)
                    }
                    Button {
                        if email.contains("@") || !email.isEmpty {
                            store.logado = true
                            store.persist()
                        } else {
                            erro = "Digite qualquer e-mail pra entrar :)"
                        }
                    } label: {
                        Text("Entrar")
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(Capsule().fill(Color.white.opacity(0.22)))
                    }
                    Button("Esqueci minha senha (falsa também)") {
                        erro = "Mandamos um código por e-mail... para o mesmo e-mail."
                    }
                    .font(.system(size: 13))
                    .foregroundColor(.white.opacity(0.85))
                }
                .padding(.horizontal, 24)
                Spacer()
                Text("Demonstração · dados salvos só neste aparelho")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.6))
                    .padding(.bottom, 20)
            }
        }
    }
}