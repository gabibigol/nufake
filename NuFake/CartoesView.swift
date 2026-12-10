import SwiftUI

// MARK: - Meus cartões (clone)

struct CartaoRow: View {
    let c: Cartao
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: c.virtual ? "rectangle.dashed" : "creditcard.fill")
                .font(.system(size: 20))
                .foregroundColor(Nu.cinzaTexto)
                .frame(width: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(c.nome)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Nu.texto)
                Text(".... \(c.quatro) · Micro Business")
                    .font(.system(size: 13))
                    .foregroundColor(Nu.cinzaTexto)
            }
            Spacer()
            if c.bloqueado {
                Text("Bloqueado")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .background(Capsule().fill(Color.red.opacity(0.85)))
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity)
        .background(NuCard())
    }
}

struct CartoesView: View {
    @StateObject private var store = Store.shared
    @State private var aba = 0
    @State private var mostrarNovoVirtual = false
    @State private var mostrarBloqueio = false
    @State private var alertaCarteira: String? = nil

    private var virtuais: [Cartao] { store.cartoes.filter { $0.virtual } }
    private var fisicos: [Cartao] { store.cartoes.filter { !$0.virtual } }

    var body: some View {
        VStack(spacing: 0) {
            NuHeader(titulo: "Meus cartões", mostrarVoltar: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack(spacing: 8) {
                        pillTab("Nu Empresas", on: aba == 0) { aba = 0 }
                        pillTab("Adicionais", on: aba == 1) { aba = 1 }
                        Spacer()
                    }

                    if aba == 0 {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 14) {
                                CircleAction(label: "Criar cartão virtual", icon: "plus") { mostrarNovoVirtual = true }
                                CircleAction(label: "Bloquear cartões", icon: "lock.rectangle") { mostrarBloqueio = true }
                                CircleAction(label: "Adicionar à carteira", icon: "wallet.pass") {
                                    alertaCarteira = "Cartões adicionados à Apple Wallet (falsa, claro)."
                                }
                                CircleAction(label: "Ajustar limites", icon: "slider.horizontal.3", rot: .limites)
                            }
                            .padding(.horizontal, 2)
                        }

                        Text("Virtuais (\(virtuais.count))")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Nu.texto)
                        ForEach(virtuais) { c in CartaoRow(c: c) }
                        Button {
                            mostrarNovoVirtual = true
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "plus").foregroundColor(Nu.roxo)
                                Text("Criar novo cartão virtual")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundColor(Nu.roxo)
                                Spacer()
                            }
                            .padding(14)
                            .frame(maxWidth: .infinity)
                            .background(NuCard())
                        }

                        Text("Físico")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Nu.texto)
                        ForEach(fisicos) { c in CartaoRow(c: c) }
                    } else {
                        VStack(spacing: 10) {
                            Image(systemName: "person.2.badge.plus")
                                .font(.system(size: 34)).foregroundColor(Nu.cinzaTexto)
                            Text("Nenhum cartão adicional por aqui.")
                                .font(.system(size: 14)).foregroundColor(Nu.cinzaTexto)
                            Text("Cartões de sócios e sócias aparecem nesta aba.")
                                .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                    }
                    Color.clear.frame(height: 40)
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .sheet(isPresented: $mostrarNovoVirtual) { NovoCartaoSheet(virtual: true) }
        .sheet(isPresented: $mostrarBloqueio) { BloqueioSheet() }
        .alert("Carteira", isPresented: .init(get: { alertaCarteira != nil }, set: { if !$0 { alertaCarteira = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alertaCarteira ?? "")
        }
    }

    private func pillTab(_ t: String, on: Bool, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            Text(t)
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(on ? .white : Nu.cinzaTexto)
                .padding(.horizontal, 16).padding(.vertical, 8)
                .background(Capsule().fill(on ? Nu.roxo : Nu.cardCinza))
        }
        .buttonStyle(.plain)
    }
}

struct NovoCartaoSheet: View {
    let virtual: Bool
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = Store.shared
    @State private var nome = ""
    @State private var quatro = ""

    var body: some View {
        VStack(spacing: 16) {
            Text(virtual ? "Novo cartão virtual" : "Novo cartão físico")
                .font(.system(size: 20, weight: .bold))
            TextField("Nome do cartão", text: $nome)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            TextField("4 dígitos finais", text: $quatro)
                .keyboardType(.numberPad)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            Button {
                let n = nome.isEmpty ? (virtual ? "novo virtual" : "novo físico") : nome
                let q = quatro.count >= 4 ? String(quatro.suffix(4)) : String(format: "%04d", Int.random(in: 0...9999))
                store.addCartao(Cartao(nome: n, quatro: q, virtual: virtual))
                dismiss()
            } label: {
                Text("Criar")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(Capsule().fill(Nu.roxo))
            }
            Button("Cancelar") { dismiss() }
                .font(.system(size: 14)).foregroundColor(Nu.cinzaTexto)
        }
        .padding(20)
    }
}

struct BloqueioSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = Store.shared
    var body: some View {
        VStack(spacing: 12) {
            Text("Bloquear cartões")
                .font(.system(size: 20, weight: .bold))
            ForEach(store.cartoes) { c in
                HStack {
                    VStack(alignment: .leading) {
                        Text(c.nome).font(.system(size: 14, weight: .semibold))
                        Text(".... \(c.quatro)").font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { c.bloqueado },
                        set: { _ in store.toggleBloqueio(c) }
                    ))
                    .labelsHidden()
                }
                .padding(12)
                .background(NuCard())
            }
            Button("Fechar") { dismiss() }
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Nu.roxo)
        }
        .padding(20)
    }
}