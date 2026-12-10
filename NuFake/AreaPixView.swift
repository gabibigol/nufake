import SwiftUI

// MARK: - Área Pix (clone)

struct AreaPixView: View {
    @StateObject private var store = Store.shared
    @State private var alerta: (String, String)? = nil

    var body: some View {
        VStack(spacing: 0) {
            NuHeader(titulo: "Área Pix", mostrarVoltar: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    // Banner placa QR
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Ative sua placa QR Code")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(Nu.texto)
                            Text("A placa QR Code chegou, ative e comece a receber na hora e sem taxas.")
                                .font(.system(size: 12))
                                .foregroundColor(Nu.cinzaTexto)
                        }
                        Spacer()
                        Image(systemName: "qrcode")
                            .font(.system(size: 26))
                            .foregroundColor(Nu.roxo)
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.white))
                    }
                    .padding(14)
                    .background(RoundedRectangle(cornerRadius: 14).fill(Nu.roxoClaro))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Nu.roxoBorda, lineWidth: 1))

                    VStack(spacing: 16) {
                        HStack(spacing: 14) {
                            CircleAction(label: "Transferir", icon: "arrow.up.arrow.down", rot: .pagar)
                            CircleAction(label: "Pix no crédito", icon: "creditcard") {
                                alerta = ("Pix no crédito", "Só acceptance mesmo: fatura falsa, juros falsos.")
                            }
                            CircleAction(label: "Ler QR code", icon: "viewfinder") {
                                alerta = ("Ler QR code", "Aponte a câmera (falsa) para o QR.")
                            }
                        }
                        HStack(spacing: 14) {
                            CircleAction(label: "Pix Copia e Cola", icon: "doc.on.clipboard") {
                                alerta = ("Pix Copia e Cola", "Cole o código 00020101... (falso) abaixo.")
                            }
                            CircleAction(label: "Cobrar", icon: "bubble.left.and.text.bubble.right", rot: .caixinhas)
                            CircleAction(label: "Depositar", icon: "arrow.down.circle") {
                                alerta = ("Depositar", "Dinheiro imaginário não sai da carteira.")
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)

                    Divider()
                    Text("Preferências").font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.cinzaTexto)
                    VStack(spacing: 0) {
                        ChevronRow(titulo: "Pix automático", action: {
                            alerta = ("Pix automático", "Automático também é automático falsamente.")
                        })
                        Divider().padding(.vertical, 10)
                        ChevronRow(titulo: "Registrar ou trazer chaves", rot: .chaves)
                        Divider().padding(.vertical, 10)
                        ChevronRow(titulo: "Meus limites", rot: .limites)
                    }
                    .padding(14)
                    .background(NuCard())

                    Divider()
                    Text("Suporte").font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.cinzaTexto)
                    VStack(spacing: 0) {
                        ChevronRow(titulo: "Contestação de transações Pix", action: {
                            alerta = ("Contestação", "Aberta contestação falsa nº \(Int.random(in: 1000...9999)).")
                        })
                        Divider().padding(.vertical, 10)
                        ChevronRow(titulo: "Histórico de comprovantes", rot: .historico)
                    }
                    .padding(14)
                    .background(NuCard())

                    Color.clear.frame(height: 40)
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .alert(alerta?.0 ?? "", isPresented: .init(get: { alerta != nil }, set: { if !$0 { alerta = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(alerta?.1 ?? "")
        }
    }
}

// MARK: - Fluxo de transferência (Pix / TED / DOC)

struct TransferirView: View {
    @StateObject private var store = Store.shared
    @State private var etapa = 1
    @State private var chaveDigitada = ""
    @State private var recebedorNome = ""
    @State private var recebedorDoc = ""
    @State private var recebedorBanco = "Nubank"
    @State private var valorTxt = ""
    @State private var descricao = ""
    @State private var tipo = "Pix"
    @State private var quando = Date()
    @State private var confirmar = false
    @State private var erro: String? = nil
    @State private var criado: Comprovante? = nil

    private var favoritos: [Contato] { store.contatos.filter { $0.favorito } }

    var body: some View {
        VStack(spacing: 0) {
            NuHeader(
                titulo: etapa == 1 ? "Para quem você quer transferir?" : (etapa == 2 ? "Quanto e como pagar?" : "Comprovante"),
                mostrarVoltar: true,
                voltar: { if etapa > 1 { etapa -= 1 } }
            )
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    switch etapa {
                    case 1: etapa1
                    case 2: etapa2
                    default:
                        if let c = criado {
                            ComprovanteView(comprovante: c, embutido: true)
                        }
                    }
                    Color.clear.frame(height: 40)
                }
                .padding(.horizontal, 16)
                .padding(.top, 16)
            }
        }
        .background(Color.white.ignoresSafeArea())
        .confirmationDialog("Senha de 4 dígitos (falsa)", isPresented: $confirmar, titleVisibility: .visible) {
            Button("Confirmar com 1234") { emitir() }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Tipicamente, o Nubank falso pede a senha de 4 dígitos antes de confirmar.")
        }
        .alert(erro ?? "", isPresented: .init(get: { erro != nil }, set: { if !$0 { erro = nil } })) {
            Button("OK", role: .cancel) {}
        }
    }

    // MARK: Etapa 1 — destinatário

    private var etapa1: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 10) {
                TextField("Nome, CPF/CNPJ ou chave Pix", text: $chaveDigitada)
                    .padding(.vertical, 8)
                Image(systemName: "qrcode.viewfinder")
                    .font(.system(size: 20))
                    .foregroundColor(Nu.cinzaTexto)
            }
            .overlay(Rectangle().frame(height: 1).foregroundColor(Nu.borda), alignment: .bottom)

            Text("Você sempre costuma pagar")
                .font(.system(size: 13)).foregroundColor(Nu.cinzaTexto)
            HStack(spacing: 18) {
                ForEach(favoritos) { c in
                    Button {
                        escolher(c)
                    } label: {
                        VStack(spacing: 6) {
                            AvatarInicial(nome: c.nome)
                            Text(c.nome).font(.system(size: 12, weight: .semibold)).foregroundColor(Nu.texto)
                                .lineLimit(1)
                            Text(c.banco).font(.system(size: 10)).foregroundColor(Nu.cinzaTexto)
                                .lineLimit(1)
                        }
                        .frame(width: 92)
                    }
                    .buttonStyle(.plain)
                }
            }

            Text("Todos os seus contatos")
                .font(.system(size: 13)).foregroundColor(Nu.cinzaTexto)
            VStack(spacing: 0) {
                ForEach(store.contatos) { c in
                    Button {
                        escolher(c)
                    } label: {
                        HStack(spacing: 12) {
                            AvatarInicial(nome: c.nome)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.nome).font(.system(size: 15)).foregroundColor(Nu.texto)
                                Text(c.banco).font(.system(size: 11)).foregroundColor(Nu.cinzaTexto)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                        }
                        .padding(.vertical, 10)
                        Divider()
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(NuCard())

            Button {
                if chaveDigitada.trimmingCharacters(in: .whitespaces).isEmpty {
                    erro = "Escolha um contato ou digite uma chave."
                } else {
                    recebedorNome = chaveDigitada
                    recebedorDoc = "—"
                    recebedorBanco = "Nubank"
                    etapa = 2
                }
            } label: {
                Text("Continuar com a chave digitada")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(Capsule().fill(Nu.roxo))
            }
        }
    }

    private func escolher(_ c: Contato) {
        recebedorNome = c.nome
        recebedorDoc = c.doc
        recebedorBanco = c.banco
        chaveDigitada = c.doc
        etapa = 2
    }

    // MARK: Etapa 2 — valor e tipo

    private var etapa2: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(spacing: 6) {
                Text(recebedorNome)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(Nu.texto)
                Text(recebedorBanco + (recebedorDoc == "—" ? "" : " · " + recebedorDoc))
                    .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
            }
            .frame(maxWidth: .infinity)

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("R$").font(.system(size: 26, weight: .bold)).foregroundColor(Nu.texto)
                TextField("0,00", text: $valorTxt)
                    .keyboardType(.decimalPad)
                    .font(.system(size: 40, weight: .bold))
                    .foregroundColor(Nu.texto)
            }
            .frame(maxWidth: .infinity)

            Text("Saldo disponível: \(Store.moeda(store.saldo))")
                .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                .frame(maxWidth: .infinity)

            VStack(alignment: .leading, spacing: 6) {
                Text("Descrição (opcional)").font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                TextField("Ex.: churrasco, peças, café...", text: $descricao)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Tipo de transferência").font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                Picker("Tipo", selection: $tipo) {
                    Text("Pix").tag("Pix")
                    Text("TED").tag("TED")
                    Text("DOC").tag("DOC")
                }
                .pickerStyle(.segmented)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Data e hora").font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                DatePicker("", selection: $quando, displayedComponents: [.date, .hourAndMinute])
                    .datePickerStyle(.compact)
                    .labelsHidden()
            }

            if let valor = Store.parseMoeda(valorTxt), valor > store.saldo {
                Text("O valor passa do saldo — tudo bem, o Nubank falso deixa ficar negativo.")
                    .font(.system(size: 12, weight: .semibold)).foregroundColor(Color.orange)
            }

            Button {
                let v = Store.parseMoeda(valorTxt) ?? 0
                if v <= 0 {
                    erro = "Digita um valor maior que zero."
                } else {
                    confirmar = true
                }
            } label: {
                Text("Confirmar pagamento")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Capsule().fill(Nu.roxo))
            }
        }
    }

    private func emitir() {
        let v = Store.parseMoeda(valorTxt) ?? 0
        let c = Comprovante(
            tipo: tipo,
            valor: v,
            descricao: descricao,
            chave: chaveDigitada.isEmpty ? recebedorDoc : chaveDigitada,
            pagadorNome: store.nome,
            pagadorDoc: store.cpf,
            pagadorPSP: store.psp,
            recebedorNome: recebedorNome,
            recebedorDoc: recebedorDoc,
            recebedorPSP: recebedorBanco,
            idTransacao: Store.e2e(),
            dataHora: quando
        )
        store.addComprovante(c)
        criado = c
        etapa = 3
    }
}