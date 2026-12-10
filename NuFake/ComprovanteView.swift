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

// MARK: - O cartão do comprovante (também é o que vira imagem)

struct ComprovanteCard: View {
    let c: Comprovante
    let saldo: String

    static func status(_ tipo: String) -> String {
        switch tipo {
        case "TED": return "TED CONFIRMADA"
        case "DOC": return "DOC CONFIRMADO"
        default: return "PIX CONFIRMADO"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Comprovante")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Nu.texto)
                Spacer()
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 15)).foregroundColor(Nu.cinzaTexto)
                Image(systemName: "square.and.arrow.down")
                    .font(.system(size: 15)).foregroundColor(Nu.cinzaTexto)
            }
            Text("Saldo: \(saldo)")
                .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
            Divider()

            VStack(spacing: 8) {
                ZStack {
                    Circle().fill(Nu.roxoClaro).frame(width: 54, height: 54)
                    Image(systemName: "checkmark")
                        .font(.system(size: 24, weight: .heavy)).foregroundColor(Nu.roxo)
                }
                Text(Self.status(c.tipo))
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundColor(Nu.roxo)
            }
            .frame(maxWidth: .infinity)

            VStack(spacing: 4) {
                Text(Store.moeda(c.valor))
                    .font(.system(size: 30, weight: .heavy))
                    .foregroundColor(Nu.texto)
                if !c.descricao.isEmpty {
                    Text(c.descricao)
                        .font(.system(size: 14)).foregroundColor(Nu.cinzaTexto)
                }
            }
            .frame(maxWidth: .infinity)

            bloco(titulo: "INFORMAÇÕES DO PAGADOR", nome: c.pagadorNome, doc: c.pagadorDoc, psp: c.pagadorPSP)
            bloco(titulo: "INFORMAÇÕES DO DESTINATÁRIO", nome: c.recebedorNome, doc: c.recebedorDoc, psp: c.recebedorPSP)

            linha(rotulo: "ID/Transação", valor: c.idTransacao)
            linha(rotulo: "Data/hora", valor: Store.dfDataHora.string(from: c.dataHora))
            linha(rotulo: "Valor", valor: Store.moeda(c.valor))
            if !c.descricao.isEmpty {
                linha(rotulo: "Descrição", valor: c.descricao)
            }

            Text("NuFake · comprovante falso gerado localmente")
                .font(.system(size: 9)).foregroundColor(Nu.cinzaTexto)
                .frame(maxWidth: .infinity)
        }
        .padding(20)
        .background(Color.white)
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
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 10).fill(Nu.roxoClaro))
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

    private func linha(rotulo: String, valor: String) -> some View {
        HStack {
            Text(rotulo)
                .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
            Spacer()
            Text(valor)
                .font(.system(size: 12, weight: .semibold)).foregroundColor(Nu.texto)
        }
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
        ComprovanteCard(c: comprovante, saldo: Store.moeda(store.saldo))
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
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(Nu.borda, lineWidth: 1))
                        .shadow(color: Color.black.opacity(0.06), radius: 8, y: 3)

                    if !embutido {
                        HStack(spacing: 10) {
                            botaoAcao("Compartilhar", icon: "square.and.arrow.up") { compartilhar() }
                            botaoAcao("Salvar no celular", icon: "square.and.arrow.down") { salvar() }
                        }
                        .padding(.horizontal, 8)
                    } else {
                        HStack(spacing: 10) {
                            botaoAcao("Compartilhar", icon: "square.and.arrow.up") { compartilhar() }
                            botaoAcao("Salvar no celular", icon: "square.and.arrow.down") { salvar() }
                        }
                        .padding(.horizontal, 8)
                    }

                    if let aviso = aviso {
                        Text(aviso)
                            .font(.system(size: 12, weight: .semibold)).foregroundColor(Nu.roxo)
                    }
                    Color.clear.frame(height: 30)
                }
                .padding(.top, 16)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .sheet(isPresented: $mostrarShare) { ShareSheet(items: shareItems) }
    }

    private func botaoAcao(_ t: String, icon: String, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 13))
                Text(t).font(.system(size: 14, weight: .semibold))
            }
            .foregroundColor(Nu.roxo)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Capsule().stroke(Nu.roxo, lineWidth: 1.4))
        }
        .buttonStyle(.plain)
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