import SwiftUI
import UIKit

// MARK: - Share sheet nativo

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

// MARK: - O cartão do comprovante (layout real do Nubank: header roxo + seções BACEN)

struct ComprovanteCard: View {
    let c: Comprovante
    var aoCompartilhar: () -> Void = {}
    var aoSalvar: () -> Void = {}

    static func status(_ tipo: String) -> String {
        switch tipo {
        case "TED": return "TED CONFIRMADA"
        case "DOC": return "DOC CONFIRMADO"
        default: return "PIX CONFIRMADO"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Comprovante")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)
                Spacer()
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 14))
                    .foregroundColor(.white)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
            .background(Nu.roxoEscuro)

            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Valor")
                        .font(.system(size: 11)).foregroundColor(Nu.cinzaTexto)
                    Text(Store.moeda(c.valor))
                        .font(.system(size: 28, weight: .heavy)).foregroundColor(Nu.texto)
                }

                bloco(titulo: "INFORMAÇÕES DO PAGADOR",
                      nome: c.pagadorNome, doc: c.pagadorDoc, psp: c.pagadorPSP)
                bloco(titulo: "INFORMAÇÕES DO DESTINATÁRIO",
                      nome: c.recebedorNome, doc: c.recebedorDoc, psp: c.recebedorPSP)

                Divider()

                linha(rotulo: "ID/Transação", valor: c.idTransacao, mono: true)
                linha(rotulo: "Data/hora", valor: Store.dfDataHora.string(from: c.dataHora))
                linha(rotulo: "Valor", valor: Store.moeda(c.valor))
                if !c.descricao.isEmpty {
                    linha(rotulo: "Descrição", valor: c.descricao)
                }

                HStack(spacing: 10) {
                    botao(titulo: "Compartilhar", icon: "square.and.arrow.up", tap: aoCompartilhar)
                    botao(titulo: "Salvar no celular", icon: "square.and.arrow.down", tap: aoSalvar)
                }

                Text(Self.status(c.tipo))
                    .font(.system(size: 11, weight: .heavy))
                    .foregroundColor(Nu.roxo)
                    .frame(maxWidth: .infinity)
            }
            .padding(18)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Nu.borda, lineWidth: 1))
    }

    private func bloco(titulo: String, nome: String, doc: String, psp: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(titulo)
                .font(.system(size: 10, weight: .heavy))
                .foregroundColor(Nu.cinzaTexto)
            rotuloValor("Nome", nome)
            rotuloValor("CPF/CNPJ", doc)
            rotuloValor("PSP", psp)
        }
    }

    private func rotuloValor(_ r: String, _ v: String) -> some View {
        HStack {
            Text(r + ":")
                .font(.system(size: 11)).foregroundColor(Nu.cinzaTexto)
            Spacer()
            Text(v)
                .font(.system(size: 11, weight: .semibold)).foregroundColor(Nu.texto)
                .lineLimit(1)
        }
    }

    private func linha(rotulo: String, valor: String, mono: Bool = false) -> some View {
        HStack {
            Text(rotulo)
                .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
            Spacer()
            Text(valor)
                .font(mono ? .system(size: 10, weight: .semibold, design: .monospaced)
                           : .system(size: 12, weight: .semibold))
                .foregroundColor(Nu.texto)
                .lineLimit(1)
        }
    }

    private func botao(titulo: String, icon: String, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 12))
                Text(titulo).font(.system(size: 12, weight: .semibold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 11)
            .background(Capsule().fill(Nu.roxo))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Tela do comprovante

struct ComprovanteView: View {
    let comprovante: Comprovante
    var embutido = false
    @StateObject private var store = Store.shared
    @State private var shareItems: [Any] = []
    @State private var mostrarShare = false
    @State private var aviso: String? = nil

    private var card: some View {
        ComprovanteCard(
            c: comprovante,
            aoCompartilhar: compartilhar,
            aoSalvar: salvar
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            if !embutido {
                NuHeader(titulo: "Comprovante", mostrarVoltar: true)
            }
            ScrollView {
                VStack(spacing: 16) {
                    card
                        .frame(width: 340)
                        .shadow(color: Color.black.opacity(0.08), radius: 10, y: 4)

                    if let aviso = aviso {
                        Text(aviso)
                            .font(.system(size: 12, weight: .semibold)).foregroundColor(Nu.roxo)
                    }
                    Color.clear.frame(height: 30)
                }
                .padding(.top, 18)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .sheet(isPresented: $mostrarShare) { ShareSheet(items: shareItems) }
    }

    private func imagem() -> UIImage? {
        let r = ImageRenderer(content: card
            .frame(width: 340)
            .padding(10)
            .background(Color.white))
        r.scale = 3
        return r.uiImage
    }

    private func compartilhar() {
        guard let img = imagem() else { return }
        shareItems = [img]
        mostrarShare = true
    }

    private func salvar() {
        guard let img = imagem() else { return }
        UIImageWriteToSavedPhotosAlbum(img, nil, nil, nil)
        aviso = "Salvo em Fotos. Manda no grupo da família. 💜"
    }
}