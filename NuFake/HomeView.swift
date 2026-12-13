import SwiftUI

// MARK: - Home "Dia a dia" (clone Nu Empresas)

struct HomeView: View {
    @StateObject private var store = Store.shared
    @Binding var tab: NuTab
    @State private var slide = 0
    @State private var mostrarParcelas = false
    @State private var avaliou = false

    private let slides: [(String, String)] = [
        ("Evite juros e multas. Pague a guia DAS no débito automático.", "calendar.badge.checkmark"),
        ("Traga seus dados e tenha melhores ofertas na sua conta PJ.", "square.grid.2x2"),
        ("Volte a cobrar com link de pagamento e receba na hora.", "link")
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                NuHeader()

                VStack(alignment: .leading, spacing: 16) {
                    // Cartão de aviso (link de pagamento)
                    HStack(spacing: 12) {
                        ZStack {
                            Circle().fill(Nu.roxo).frame(width: 40, height: 40)
                            Image(systemName: "link").foregroundColor(.white).font(.system(size: 16, weight: .semibold))
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Volte a cobrar com link de pagamento")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Nu.texto)
                        }
                        Spacer()
                        Image(systemName: "ellipsis").foregroundColor(Nu.cinzaTexto)
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity)
                    .background(NuCard())

                    // Saldo
                    NavigationLink(value: Rota.editar) {
                        HStack {
                            Text("Conta Nu Empresas")
                                .font(.system(size: 15))
                                .foregroundColor(Nu.cinzaTexto)
                            Image(systemName: "chevron.right").font(.system(size: 11)).foregroundColor(Nu.cinzaTexto)
                            Spacer()
                            Text(store.ocultarSaldo ? "R$ ••••" : Store.moeda(store.saldo))
                                .font(.system(size: 20, weight: .bold))
                                .foregroundColor(Nu.texto)
                        }
                    }
                    .buttonStyle(.plain)

                    // Pills + editar
                    HStack(spacing: 8) {
                        pill("Conectar", icon: "bolt.fill", cor: Color.orange)
                        pill("Conectar", icon: "flame.fill", cor: Color.red)
                        Spacer()
                        NavigationLink(value: Rota.editar) {
                            Image(systemName: "pencil")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(Nu.texto)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(Nu.circulo))
                        }
                        .buttonStyle(.plain)
                    }

                    // Ações rápidas
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(alignment: .top, spacing: 14) {
                            CircleAction(label: "Área Pix e Transferir", icon: "diamond.fill", rot: .areaPix)
                            CircleAction(label: "Tap to Pay no iPhone", icon: "wave.3.right", badge: "Na hora", rot: .areaPix)
                            CircleAction(label: "Cobrar com Caixinhas PJ link", icon: "link.circle.fill", badge: "Na hora", rot: .caixinhas)
                            CircleAction(label: "Pagar", icon: "qrcode.viewfinder", rot: .pagar)
                            CircleAction(label: "Ver comprovantes", icon: "barcode.viewfinder", rot: .historico)
                        }
                        .padding(.horizontal, 2)
                    }

                    // Carrossel
                    TabView(selection: $slide) {
                        ForEach(0..<slides.count, id: \.self) { i in
                            HStack(spacing: 10) {
                                Image(systemName: slides[i].1)
                                    .font(.system(size: 20))
                                    .foregroundColor(Nu.roxo)
                                Text(slides[i].0)
                                    .font(.system(size: 13))
                                    .foregroundColor(Nu.texto)
                                Spacer(minLength: 0)
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity, minHeight: 74, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Nu.cardCinza))
                            .tag(i)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: .always))
                    .frame(height: 110)

                    // Cartão de crédito
                    VStack(alignment: .leading, spacing: 10) {
                        ChevronRow(titulo: "Cartão de crédito", rot: .cartoes)
                        Text("Fatura atual").font(.system(size: 13)).foregroundColor(Nu.cinzaTexto)
                        Text(store.ocultarSaldo ? "R$ ••••" : Store.moeda(store.fatura))
                            .font(.system(size: 24, weight: .bold)).foregroundColor(Nu.texto)
                        Text(store.ocultarSaldo ? "Limite disponível de ••••" : "Limite disponível de \(Store.moeda(store.limite))")
                            .font(.system(size: 13)).foregroundColor(Nu.cinzaTexto)
                        Text("Não espere a fatura fechar para se organizar: parcele já sua fatura e parte das próximas.")
                            .font(.system(size: 13)).foregroundColor(Nu.cinzaTexto)
                        HStack(spacing: 10) {
                            Button {
                                mostrarParcelas = true
                            } label: {
                                Text("Simular parcelas")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Nu.texto)
                                    .padding(.horizontal, 18).padding(.vertical, 10)
                                    .background(Capsule().fill(Nu.cardCinza))
                            }
                            NavigationLink(value: Rota.cartoes) {
                                HStack(spacing: 6) {
                                    Image(systemName: "creditcard")
                                    Text("Meus cartões").font(.system(size: 14, weight: .semibold))
                                }
                                .foregroundColor(Nu.texto)
                                .padding(.horizontal, 18).padding(.vertical, 10)
                                .background(Capsule().fill(Nu.cardCinza))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(NuCard())

                    // Empréstimos
                    VStack(alignment: .leading, spacing: 8) {
                        ChevronRow(titulo: "Empréstimos", rot: .limites)
                        Text("Por enquanto, você não tem limite disponível para empréstimos PJ")
                            .font(.system(size: 13)).foregroundColor(Nu.cinzaTexto)
                    }
                    .padding(16)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(NuCard())

                    Button {
                        avaliou = true
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: "heart.fill").foregroundColor(Nu.roxo)
                            Text("Avalie esta tela").font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.roxo)
                        }
                    }
                    .padding(.top, 4)

                    Color.clear.frame(height: 90)
                }
                .padding(.horizontal, 16)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .sheet(isPresented: $mostrarParcelas) { SimularParcelasView(fatura: store.fatura) }
        .alert("Obrigado pelo coração!", isPresented: $avaliou) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Sua nota foi para o Nubank falso. 💜")
        }
    }

    private func pill(_ txt: String, icon: String, cor: Color) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).font(.system(size: 11)).foregroundColor(cor)
            Text(txt).font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.texto)
            Image(systemName: "plus").font(.system(size: 10, weight: .bold)).foregroundColor(Nu.texto)
        }
        .padding(.horizontal, 14).padding(.vertical, 9)
        .background(Capsule().fill(Nu.cardCinza))
    }
}

// MARK: - Simulador de parcelas

struct SimularParcelasView: View {
    let fatura: Double
    @Environment(\.dismiss) private var dismiss
    @State private var n = 4

    var body: some View {
        VStack(spacing: 20) {
            Text("Simular parcelas")
                .font(.system(size: 22, weight: .bold))
            Text("Fatura atual: \(Store.moeda(fatura))")
                .font(.system(size: 14)).foregroundColor(Nu.cinzaTexto)
            Picker("Parcelas", selection: $n) {
                ForEach(2...12, id: \.self) { i in
                    Text("\(i)x").tag(i)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            VStack(spacing: 6) {
                ForEach(0..<min(n, 6), id: \.self) { i in
                    HStack {
                        Text("\(i + 1)ª parcela").font(.system(size: 14))
                        Spacer()
                        Text(Store.moeda((fatura / Double(n)).rounded(toPlace: 2)))
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .padding(.horizontal, 20)
                }
            }
            Text("Sem juros nesta simulação falsa 😉")
                .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
            Button {
                dismiss()
            } label: {
                Text("Fechar")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(Nu.roxo))
            }
            .padding(.horizontal, 20)
            Spacer()
        }
        .padding(.top, 24)
    }
}