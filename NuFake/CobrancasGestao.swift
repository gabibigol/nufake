import SwiftUI

// MARK: - Cobranças

struct CobrancasView: View {
    @StateObject private var store = Store.shared
    @State private var novo = false

    var body: some View {
        VStack(spacing: 0) {
            NuHeader(titulo: "Cobranças")
            Button {
                novo = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                    Text("Nova cobrança")
                }
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
                .background(Capsule().fill(Nu.roxo))
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)

            if store.cobrancas.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "bubble.left.and.text.bubble.right")
                        .font(.system(size: 36)).foregroundColor(Nu.cinzaTexto)
                    Text("Nenhuma cobrança.").font(.system(size: 15, weight: .semibold)).foregroundColor(Nu.texto)
                    Text("Cobre alguém (falsamente) pelo botão acima.")
                        .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(store.cobrancas) { c in
                        HStack(spacing: 12) {
                            Button {
                                store.toggleCobranca(c)
                            } label: {
                                Image(systemName: c.paga ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 22))
                                    .foregroundColor(c.paga ? Color.green : Nu.cinzaTexto)
                            }
                            .buttonStyle(.plain)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.quem)
                                    .font(.system(size: 15, weight: .semibold)).foregroundColor(Nu.texto)
                                Text("Vence " + Store.dfData.string(from: c.vencimento) +
                                        (c.paga ? " · paga" : (c.vencimento < Date() ? " · vencida" : "")))
                                    .font(.system(size: 11))
                                    .foregroundColor(c.paga ? Color.green : (c.vencimento < Date() ? .red : Nu.cinzaTexto))
                            }
                            Spacer()
                            Text(Store.moeda(c.valor))
                                .font(.system(size: 15, weight: .bold)).foregroundColor(Nu.texto)
                            Button {
                                store.removeCobranca(c)
                            } label: {
                                Image(systemName: "trash").font(.system(size: 14)).foregroundColor(.red.opacity(0.7))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { Color.clear.frame(height: 80) }
        .sheet(isPresented: $novo) { NovaCobrancaSheet() }
    }
}

struct NovaCobrancaSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = Store.shared
    @State private var quem = ""
    @State private var valor = ""
    @State private var venc = Date()

    var body: some View {
        VStack(spacing: 14) {
            Text("Nova cobrança").font(.system(size: 20, weight: .bold))
            TextField("Quem vai pagar", text: $quem).padding(12).background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            TextField("Valor (R$)", text: $valor).keyboardType(.decimalPad).padding(12).background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            DatePicker("Vencimento", selection: $venc, displayedComponents: .date)
                .datePickerStyle(.compact).labelsHidden()
            Button {
                let v = Store.parseMoeda(valor) ?? 0
                store.addCobranca(Cobranca(quem: quem.isEmpty ? "Alguém" : quem, valor: v, vencimento: venc))
                dismiss()
            } label: {
                Text("Criar cobrança")
                    .font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 13)
                    .background(Capsule().fill(Nu.roxo))
            }
            Button("Cancelar") { dismiss() }.font(.system(size: 14)).foregroundColor(Nu.cinzaTexto)
        }
        .padding(20)
    }
}

// MARK: - Gestão

struct GestaoView: View {
    @StateObject private var store = Store.shared

    private var doMes: [Comprovante] {
        let cal = Calendar.current
        return store.comprovantes.filter { cal.isDate($0.dataHora, equalTo: Date(), toGranularity: .month) }
    }

    private func somaMes(_ offset: Int) -> Double {
        let cal = Calendar.current
        guard let d = cal.date(byAdding: .month, value: -offset, to: Date()) else { return 0 }
        return store.comprovantes
            .filter { cal.isDate($0.dataHora, equalTo: d, toGranularity: .month) }
            .reduce(0) { $0 + $1.valor }
    }

    private var maxBarra: Double {
        max(1, (0..<6).map { somaMes($0) }.max() ?? 1)
    }

    var body: some View {
        VStack(spacing: 0) {
            NuHeader(titulo: "Gestão")
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Emitido no mês")
                            .font(.system(size: 13)).foregroundColor(Nu.cinzaTexto)
                        Text(Store.moeda(doMes.reduce(0) { $0 + $1.valor }))
                            .font(.system(size: 28, weight: .heavy)).foregroundColor(Nu.texto)
                        Text("\(doMes.count) comprovante(s) falso(s) neste mês")
                            .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(NuCard())

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Últimos 6 meses")
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.cinzaTexto)
                        HStack(alignment: .bottom, spacing: 10) {
                            ForEach((0..<6).reversed(), id: \.self) { off in
                                let v = somaMes(off)
                                VStack(spacing: 4) {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(Nu.roxo.opacity(0.85))
                                        .frame(width: 22, height: max(6, 90 * v / maxBarra))
                                    Text(calendarCurto(off))
                                        .font(.system(size: 9)).foregroundColor(Nu.cinzaTexto)
                                }
                            }
                            Spacer()
                        }
                        .frame(maxWidth: .infinity)
                    }
                    .padding(16).background(NuCard())

                    VStack(alignment: .leading, spacing: 10) {
                        Text("Caixinhas")
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.cinzaTexto)
                        ForEach(store.caixinhas) { cx in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(cx.nome).font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.texto)
                                    Spacer()
                                    Text("\(Store.moeda(cx.valor)) / \(Store.moeda(cx.objetivo))")
                                        .font(.system(size: 11)).foregroundColor(Nu.cinzaTexto)
                                }
                                ProgressView(value: min(1, cx.valor / max(1, cx.objetivo)))
                                    .tint(Nu.roxo)
                            }
                            .padding(.vertical, 4)
                        }
                        NavigationLink(value: Rota.caixinhas) {
                            Text("Gerenciar caixinhas").font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.roxo)
                        }
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(NuCard())

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Por tipo")
                            .font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.cinzaTexto)
                        ForEach(["Pix", "TED", "DOC"], id: \.self) { t in
                            HStack {
                                Text(t).font(.system(size: 13)).foregroundColor(Nu.texto)
                                Spacer()
                                Text("\(store.comprovantes.filter { $0.tipo == t }.count)x")
                                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.texto)
                            }
                        }
                    }
                    .padding(16).frame(maxWidth: .infinity, alignment: .leading)
                    .background(NuCard())

                    Color.clear.frame(height: 90)
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
            }
        }
        .background(Color.white.ignoresSafeArea())
    }

    private func calendarCurto(_ off: Int) -> String {
        let cal = Calendar.current
        guard let d = cal.date(byAdding: .month, value: -off, to: Date()) else { return "" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "MMM"
        return f.string(from: d).prefix(3).uppercased()
    }
}