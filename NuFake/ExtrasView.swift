import SwiftUI

// MARK: - Limites e empréstimos

struct LimitesView: View {
    @StateObject private var store = Store.shared
    var body: some View {
        VStack(spacing: 0) {
            NuHeader(titulo: "Limites", mostrarVoltar: true)
            Form {
                Section("Limites") {
                    CampoNumero(rotulo: "Limite disponível", valor: $store.limite, aoMudar: { store.persist() })
                    CampoNumero(rotulo: "Fatura atual", valor: $store.fatura, aoMudar: { store.persist() })
                }
                Section("Empréstimos") {
                    Text("Por enquanto, você não tem limite disponível para empréstimos PJ.")
                        .font(.system(size: 13)).foregroundColor(Nu.cinzaTexto)
                    NavigationLink(value: Rota.cartoes) { Linha(t: "Meus cartões", icon: "creditcard.fill") }
                }
            }
        }
        .background(Color.white.ignoresSafeArea())
    }
}

// MARK: - Chaves Pix

struct ChavesView: View {
    @StateObject private var store = Store.shared
    @State private var mostrar = false

    var body: some View {
        VStack(spacing: 0) {
            NuHeader(titulo: "Minhas chaves", mostrarVoltar: true)
            List {
                Section("Chave principal") {
                    HStack {
                        Text(store.chavePix)
                            .font(.system(size: 14, weight: .semibold)).foregroundColor(Nu.texto)
                        Spacer()
                        Text("principal")
                            .font(.system(size: 10, weight: .bold)).foregroundColor(.white)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Capsule().fill(Nu.roxo))
                    }
                }
                Section("Registradas") {
                    if store.chavesRegistradas.isEmpty {
                        Text("Nenhuma chave registrada (além da principal).")
                            .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                    }
                    ForEach(store.chavesRegistradas, id: \.self) { k in
                        HStack {
                            Text(k)
                                .font(.system(size: 14)).foregroundColor(Nu.texto)
                                .lineLimit(1)
                            Spacer()
                            Button {
                                store.chavesRegistradas.removeAll { $0 == k }
                                store.persist()
                            } label: {
                                Image(systemName: "trash").font(.system(size: 14)).foregroundColor(.red.opacity(0.7))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button {
                        mostrar = true
                    } label: {
                        Label("Registrar ou trazer chave", systemImage: "plus")
                            .font(.system(size: 14, weight: .semibold)).foregroundColor(Nu.roxo)
                    }
                }
            }
            .listStyle(.insetGrouped)
        }
        .sheet(isPresented: $mostrar) { NovaChaveSheet() }
    }
}

struct NovaChaveSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = Store.shared
    @State private var tipo = "Telefone"
    @State private var valor = ""

    var body: some View {
        VStack(spacing: 14) {
            Text("Registrar chave").font(.system(size: 20, weight: .bold))
            Picker("Tipo", selection: $tipo) {
                Text("Telefone").tag("Telefone")
                Text("E-mail").tag("E-mail")
                Text("CPF/CNPJ").tag("CPF/CNPJ")
                Text("Aleatória").tag("Aleatória")
            }
            .pickerStyle(.segmented)
            if tipo != "Aleatória" {
                TextField("Valor da chave", text: $valor)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            }
            Button {
                let k: String
                if tipo == "Aleatória" {
                    k = UUID().uuidString.lowercased()
                } else {
                    k = valor.trimmingCharacters(in: .whitespaces)
                }
                if !k.isEmpty {
                    store.chavesRegistradas.append(k)
                    store.persist()
                }
                dismiss()
            } label: {
                Text("Registrar")
                    .font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 13)
                    .background(Capsule().fill(Nu.roxo))
            }
            Button("Cancelar") { dismiss() }
                .font(.system(size: 14)).foregroundColor(Nu.cinzaTexto)
        }
        .padding(20)
    }
}

// MARK: - Caixinhas

struct CaixinhasView: View {
    @StateObject private var store = Store.shared
    @State private var nova = false
    @State private var depositarEm: Caixinha? = nil

    var body: some View {
        VStack(spacing: 0) {
            NuHeader(titulo: "Caixinhas", mostrarVoltar: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(store.caixinhas) { cx in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(cx.nome)
                                    .font(.system(size: 15, weight: .bold)).foregroundColor(Nu.texto)
                                Spacer()
                                Button {
                                    store.removeCaixinha(cx)
                                } label: {
                                    Image(systemName: "trash").font(.system(size: 14)).foregroundColor(.red.opacity(0.7))
                                }
                                .buttonStyle(.plain)
                            }
                            ProgressView(value: min(1, cx.valor / max(1, cx.objetivo)))
                                .tint(Nu.roxo)
                            HStack {
                                Text(Store.moeda(cx.valor))
                                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.texto)
                                Text("de " + Store.moeda(cx.objetivo))
                                    .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                                Spacer()
                                Button("Depositar") { depositarEm = cx }
                                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Nu.roxo)
                            }
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(NuCard())
                    }
                    Button {
                        nova = true
                    } label: {
                        Label("Nova caixinha", systemImage: "plus")
                            .font(.system(size: 14, weight: .semibold)).foregroundColor(Nu.roxo)
                    }
                    Color.clear.frame(height: 90)
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .sheet(isPresented: $nova) { NovaCaixinhaSheet() }
        .sheet(item: $depositarEm) { cx in DepositoSheet(caixinha: cx) }
    }
}

struct NovaCaixinhaSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = Store.shared
    @State private var nome = ""
    @State private var valor = "0,00"
    @State private var objetivo = ""

    var body: some View {
        VStack(spacing: 14) {
            Text("Nova caixinha").font(.system(size: 20, weight: .bold))
            TextField("Nome (ex.: Reserva)", text: $nome)
                .padding(12).background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            TextField("Valor inicial", text: $valor)
                .keyboardType(.decimalPad)
                .padding(12).background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            TextField("Objetivo", text: $objetivo)
                .keyboardType(.decimalPad)
                .padding(12).background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            Button {
                store.addCaixinha(Caixinha(
                    nome: nome.isEmpty ? "Caixinha" : nome,
                    valor: Store.parseMoeda(valor) ?? 0,
                    objetivo: Store.parseMoeda(objetivo) ?? 0
                ))
                dismiss()
            } label: {
                Text("Criar caixinha")
                    .font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 13)
                    .background(Capsule().fill(Nu.roxo))
            }
            Button("Cancelar") { dismiss() }
                .font(.system(size: 14)).foregroundColor(Nu.cinzaTexto)
        }
        .padding(20)
    }
}

struct DepositoSheet: View {
    let caixinha: Caixinha
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = Store.shared
    @State private var valor = ""

    var body: some View {
        VStack(spacing: 14) {
            Text("Depositar em \(caixinha.nome)")
                .font(.system(size: 18, weight: .bold))
                .multilineTextAlignment(.center)
            TextField("Valor", text: $valor)
                .keyboardType(.decimalPad)
                .padding(12).background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            Text("O valor sai do saldo da conta.")
                .font(.system(size: 11)).foregroundColor(Nu.cinzaTexto)
            Button {
                let v = Store.parseMoeda(valor) ?? 0
                if v > 0 { store.depositarCaixinha(caixinha, v) }
                dismiss()
            } label: {
                Text("Depositar")
                    .font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 13)
                    .background(Capsule().fill(Nu.roxo))
            }
            Button("Cancelar") { dismiss() }
                .font(.system(size: 14)).foregroundColor(Nu.cinzaTexto)
        }
        .padding(20)
    }
}