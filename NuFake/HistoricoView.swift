import SwiftUI

// MARK: - Histórico de comprovantes

struct HistoricoView: View {
    @Binding var path: NavigationPath
    @StateObject private var store = Store.shared

    var body: some View {
        VStack(spacing: 0) {
            NuHeader(titulo: "Comprovantes", mostrarVoltar: true, voltar: { path.removeLast() })
            if store.comprovantes.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "doc.text.magnifyingglass")
                        .font(.system(size: 36)).foregroundColor(Nu.cinzaTexto)
                    Text("Nenhum comprovante ainda.")
                        .font(.system(size: 15, weight: .semibold)).foregroundColor(Nu.texto)
                    Text("Faça um Pix (falso) na Área Pix e ele aparece aqui.")
                        .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.white)
            } else {
                List {
                    ForEach(store.comprovantes) { c in
                        Button {
                            path.append(Rota.comprovante(c.id))
                        } label: {
                            HStack(spacing: 12) {
                                ZStack {
                                    Circle()
                                        .fill(c.tipo == "Pix" ? Nu.roxoClaro : Nu.cardCinza)
                                        .frame(width: 40, height: 40)
                                    Image(systemName: c.tipo == "Pix" ? "diamond.fill" : "banknote.fill")
                                        .foregroundColor(Nu.roxo)
                                }
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(c.recebedorNome)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundColor(Nu.texto)
                                        .lineLimit(1)
                                    Text(Store.dfDataHora.string(from: c.dataHora) + " · " + c.tipo)
                                        .font(.system(size: 11)).foregroundColor(Nu.cinzaTexto)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Text("- " + Store.moeda(c.valor))
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(Nu.texto)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .onDelete { offsets in
                        store.comprovantes.remove(atOffsets: offsets)
                        store.persist()
                    }
                }
                .listStyle(.plain)
            }
        }
    }
}