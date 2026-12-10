import SwiftUI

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

struct RootView: View {
    @StateObject private var store = Store.shared
    @State private var tab: NuTab = .diaADia
    @State private var path = NavigationPath()

    var body: some View {
        Group {
            if store.logado {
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
            } else {
                LoginView()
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