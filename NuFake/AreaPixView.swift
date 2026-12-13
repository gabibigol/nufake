import SwiftUI

// MARK: - Área Pix (clone fiel do app real)

struct AreaPixView: View {
    @StateObject private var store = Store.shared
    @State private var alerta: (String, String)? = nil

    var body: some View {
        VStack(spacing: 0) {
            NuHeader(titulo: "Área Pix", mostrarVoltar: true)
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Text("Envie e receba pagamentos a qualquer hora e dia da semana, sem pagar nada por isso.")
                        .font(.system(size: 14))
                        .foregroundColor(Nu.cinzaTexto)

                    VStack(alignment: .leading, spacing: 14) {
                        Text("Enviar")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Nu.cinzaTexto)
                        HStack(spacing: 16) {
                            CircleAction(label: "Transferir", icon: "arrow.up.arrow.down", rot: .pagar)
                            CircleAction(label: "Programar", icon: "calendar.badge.clock") {
                                alerta = ("Programar", "Agenda falsa: amanhã às 9h, sem juros imaginários.")
                            }
                            CircleAction(label: "Pix Copia e Cola", icon: "doc.on.clipboard") {
                                alerta = ("Pix Copia e Cola", "Cole o código 00020101... (falso) no campo abaixo.")
                            }
                            CircleAction(label: "Ler QR code", icon: "viewfinder") {
                                alerta = ("Ler QR code", "Aponte a câmera (falsa) para o QR.")
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    VStack(alignment: .leading, spacing: 14) {
                        Text("Receber")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Nu.cinzaTexto)
                        HStack(spacing: 16) {
                            CircleAction(label: "Cobrar", icon: "bubble.left.and.text.bubble.right") {
                                alerta = ("Cobrar", "Link de cobrança falsa enviado ao grupo da família.")
                            }
                            CircleAction(label: "Depositar", icon: "arrow.down.circle") {
                                alerta = ("Depositar", "Dinheiro imaginário não sai da carteira.")
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    VStack(spacing: 0) {
                        ChevronRow(titulo: "Registrar ou trazer chaves", rot: .chaves)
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

// MARK: - Fluxo de transferência (clone do fluxo real: valor → contato → escolha → senha → realizado)

struct TransferirView: View {
    @StateObject private var store = Store.shared
    @Environment(\.dismiss) private var dismiss

    private enum Etapa { case valor, contato, escolha, senha, feito }

    @State private var etapa: Etapa = .valor
    @State private var v = ""                  // dígitos crus do valor, ex.: "10,50"
    @State private var busca = ""
    @State private var recebedorNome = ""
    @State private var recebedorDoc = "—"
    @State private var recebedorBanco = "Nubank"
    @State private var formaCartao = false
    @State private var descricao = ""
    @State private var criado: Comprovante? = nil
    @State private var erroSenha = false

    private var favoritos: [Contato] { store.contatos.filter { $0.favorito } }

    private var valor: Double {
        let partes = v.split(separator: ",")
        let inteiro = Double(partes.isEmpty ? "" : partes[0]) ?? 0
        var dec = partes.count > 1 ? String(partes[1]) : ""
        if dec.count > 2 { dec = String(dec.prefix(2)) }
        while dec.count < 2 { dec += "0" }
        return inteiro + (Double(dec) ?? 0) / 100
    }

    private var valorFmt: String {
        let partes = v.split(separator: ",")
        let inteiro = partes.isEmpty || partes[0].isEmpty ? 0 : (Int(partes[0]) ?? 0)
        var dec = partes.count > 1 ? String(partes[1]) : ""
        if dec.count > 2 { dec = String(dec.prefix(2)) }
        while dec.count < 2 { dec += "0" }
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "pt_BR")
        f.maximumFractionDigits = 0
        let grp = f.string(from: NSNumber(value: inteiro)) ?? "0"
        return grp + "," + dec
    }

    var body: some View {
        Group {
            if etapa == .feito, let c = criado {
                telaFeito(c)
            } else {
                VStack(spacing: 0) {
                    miniHeader
                    ScrollView {
                        VStack(alignment: .leading, spacing: 18) {
                            switch etapa {
                            case .valor: telaValor
                            case .contato: telaContato
                            case .escolha: telaEscolha
                            default: telaSenha
                            }
                            Color.clear.frame(height: 30)
                        }
                        .padding(.horizontal, 20)
                        .padding(.top, 10)
                    }
                }
                .background(Color.white.ignoresSafeArea())
            }
        }
    }

    private var miniHeader: some View {
        HStack {
            Button {
                switch etapa {
                case .valor, .feito: dismiss()
                case .contato: etapa = .valor
                case .escolha: etapa = .contato
                case .senha: etapa = .escolha
                }
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Nu.texto)
            }
            Spacer()
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 6)
    }

    // MARK: Etapa 1 — valor

    private var telaValor: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Qual é o valor da\ntransferência?")
                .font(.system(size: 27, weight: .bold))
                .foregroundColor(Nu.texto)
            HStack(spacing: 6) {
                Text("Saldo disponível em conta")
                    .font(.system(size: 13)).foregroundColor(Nu.cinzaTexto)
                Text(Store.moeda(store.saldo))
                    .font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.texto)
            }
            HStack(alignment: .bottom, spacing: 12) {
                HStack(alignment: .bottom, spacing: 4) {
                    Text("R$").font(.system(size: 28, weight: .bold)).foregroundColor(Nu.texto)
                    Text(valorFmt).font(.system(size: 38, weight: .bold)).foregroundColor(Nu.texto)
                    Rectangle().frame(width: 2, height: 34).foregroundColor(Nu.roxo)
                }
                Spacer()
                Button {
                    if valor > 0 { etapa = .contato }
                } label: {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(valor > 0 ? .white : Nu.cinzaTexto)
                        .frame(width: 62, height: 62)
                        .background(Circle().fill(valor > 0 ? Nu.roxo : Nu.circulo))
                }
                .buttonStyle(.plain)
            }
            .overlay(Rectangle().frame(height: 2).foregroundColor(Nu.borda), alignment: .bottom)
            .padding(.bottom, 6)
            tecladoValor
        }
    }

    private var tecladoValor: some View {
        VStack(spacing: 10) {
            ForEach([["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], ["⌫", "0", ","]], id: \.self) { linha in
                HStack(spacing: 12) {
                    ForEach(linha, id: \.self) { t in
                        Button { teclarValor(t) } label: {
                            Text(t)
                                .font(.system(size: 24, weight: .medium))
                                .foregroundColor(Nu.texto)
                                .frame(maxWidth: .infinity)
                                .frame(height: 58)
                                .background(RoundedRectangle(cornerRadius: 14).fill(Nu.cardCinza))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func teclarValor(_ t: String) {
        if t == "⌫" { if !v.isEmpty { v.removeLast() }; return }
        if t == "," {
            if v.contains(",") { return }
            v += v.isEmpty ? "0," : ","
            return
        }
        if v.contains(",") {
            let partes = v.split(separator: ",")
            if partes.count > 1 && partes[1].count >= 2 { return }
        } else if v.count >= 9 { return }
        if v == "0" { v = t } else { v += t }
    }

    // MARK: Etapa 2 — contato

    private var telaContato: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Para quem você quer\ntransferir \(Store.moeda(valor))?")
                .font(.system(size: 25, weight: .bold))
                .foregroundColor(Nu.texto)
            (Text("Encontre um contato na sua lista ou inicie uma ")
                + Text("nova transferência").fontWeight(.bold))
                .font(.system(size: 14))
                .foregroundColor(Nu.cinzaTexto)

            HStack(spacing: 12) {
                TextField("Nome, CPF/CNPJ ou chave Pix", text: $busca)
                    .font(.system(size: 16))
                    .padding(.vertical, 8)
                Button { avancarBusca() } label: {
                    Image(systemName: "arrow.right")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(busca.isEmpty ? Nu.cinzaTexto : .white)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(busca.isEmpty ? Nu.circulo : Nu.roxo))
                }
                .buttonStyle(.plain)
            }
            .overlay(Rectangle().frame(height: 2).foregroundColor(Nu.borda), alignment: .bottom)

            Text("Contatos frequentes")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Nu.cinzaTexto)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    ForEach(favoritos) { c in
                        Button { escolher(c) } label: {
                            VStack(spacing: 6) {
                                AvatarInicial(nome: c.nome)
                                Text(c.nome.split(separator: " ").first.map(String.init) ?? c.nome)
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(Nu.texto)
                                    .lineLimit(1)
                            }
                            .frame(width: 76)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Text("Todos os contatos")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Nu.cinzaTexto)
            VStack(spacing: 0) {
                ForEach(store.contatos) { c in
                    Button { escolher(c) } label: {
                        HStack(spacing: 12) {
                            AvatarInicial(nome: c.nome)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.nome).font(.system(size: 15)).foregroundColor(Nu.texto)
                                Text(c.banco).font(.system(size: 11)).foregroundColor(Nu.cinzaTexto)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                        }
                        .padding(.vertical, 10)
                        Divider()
                    }
                    .buttonStyle(.plain)
                }
            }
            .background(NuCard())
        }
    }

    private func escolher(_ c: Contato) {
        recebedorNome = c.nome
        recebedorDoc = c.doc
        recebedorBanco = c.banco
        etapa = .escolha
    }

    private func avancarBusca() {
        let t = busca.trimmingCharacters(in: .whitespaces)
        if t.isEmpty { return }
        if let c = store.contatos.first(where: {
            $0.nome.localizedCaseInsensitiveContains(t) || $0.doc.contains(t)
        }) {
            escolher(c)
            return
        }
        recebedorNome = t
        recebedorDoc = "—"
        recebedorBanco = "Nubank"
        etapa = .escolha
    }

    // MARK: Etapa 3 — escolher como transferir

    private var telaEscolha: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(recebedorNome)
                    .font(.system(size: 20, weight: .bold)).foregroundColor(Nu.texto)
                Text(recebedorBanco + (recebedorDoc == "—" ? "" : " · " + recebedorDoc))
                    .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
            }
            Text("Escolher como transferir")
                .font(.system(size: 15, weight: .semibold)).foregroundColor(Nu.texto)

            opcaoForma(titulo: "Saldo em conta", sub: Store.moeda(store.saldo), on: !formaCartao) {
                formaCartao = false
            }
            opcaoForma(titulo: "Cartão de crédito",
                       sub: ".... \(store.cartoes.first?.quatro ?? "0000") · cai na fatura falsa",
                       on: formaCartao) {
                formaCartao = true
            }

            VStack(alignment: .leading, spacing: 6) {
                Text("Descrição (opcional)")
                    .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                TextField("Ex.: churrasco, peças, café...", text: $descricao)
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            }

            Button {
                erroSenha = false
                etapa = .senha
            } label: {
                Text("Transferir \(Store.moeda(valor))")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Capsule().fill(Nu.roxo))
            }
        }
    }

    private func opcaoForma(titulo: String, sub: String, on: Bool, tap: @escaping () -> Void) -> some View {
        Button(action: tap) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(titulo).font(.system(size: 15, weight: .semibold)).foregroundColor(Nu.texto)
                    Text(sub).font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
                }
                Spacer()
                Image(systemName: on ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 22))
                    .foregroundColor(on ? Nu.roxo : Nu.cinzaTexto.opacity(0.5))
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(on ? Nu.roxoClaro : Color.white)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(on ? Nu.roxoBorda : Nu.borda, lineWidth: 1))
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: Etapa 4 — senha de 4 dígitos

    private var telaSenha: some View {
        VStack(spacing: 18) {
            Text(recebedorNome)
                .font(.system(size: 17, weight: .bold)).foregroundColor(Nu.texto)
            Text(Store.moeda(valor))
                .font(.system(size: 32, weight: .heavy)).foregroundColor(Nu.texto)
            Text("Senha de 4 dígitos")
                .font(.system(size: 13, weight: .semibold)).foregroundColor(Nu.cinzaTexto)
            PinPad(tint: Nu.texto, circle: Nu.circulo) { ok in
                if ok { emitir() } else { erroSenha = true }
            }
            .frame(maxWidth: 300)
            if erroSenha {
                Text("Senha incorreta — a senha eletrônica é \(store.pin)")
                    .font(.system(size: 12, weight: .semibold)).foregroundColor(.red)
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Etapa 5 — pagamento realizado (tela roxa + card-ticket)

    private func telaFeito(_ c: Comprovante) -> some View {
        ZStack {
            Nu.roxo.ignoresSafeArea()
            VStack(spacing: 0) {
                HStack {
                    Button { dismiss() } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    Spacer()
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)

                Text("Pagamento realizado")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.top, 18)

                VStack(spacing: 12) {
                    ZStack {
                        Circle().fill(Nu.roxo).frame(width: 56, height: 56)
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 24)).foregroundColor(.white)
                    }
                    Text(Store.dfMesAno.string(from: c.dataHora).uppercased())
                        .font(.system(size: 12, weight: .semibold)).foregroundColor(Nu.cinzaTexto)
                    Text(c.recebedorNome.uppercased())
                        .font(.system(size: 15, weight: .bold)).foregroundColor(Nu.texto)
                        .multilineTextAlignment(.center)
                    Text(Store.moeda(c.valor))
                        .font(.system(size: 32, weight: .heavy)).foregroundColor(Nu.texto)
                    Divider().padding(.vertical, 4)
                    NavigationLink(value: Rota.comprovante(c.id)) {
                        HStack(spacing: 8) {
                            Image(systemName: "doc.text")
                                .font(.system(size: 15)).foregroundColor(Nu.texto)
                            Text("Ver comprovante")
                                .font(.system(size: 14, weight: .semibold)).foregroundColor(Nu.texto)
                            Spacer()
                        }
                        .padding(.horizontal, 4)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity)
                .background(RoundedRectangle(cornerRadius: 20).fill(Color.white))
                .padding(.horizontal, 20)
                .padding(.top, 22)

                Spacer()
            }
        }
    }

    private func emitir() {
        let desc = descricao.isEmpty
            ? (formaCartao ? "Pix no cartão (falso)" : "")
            : descricao
        let c = Comprovante(
            tipo: "Pix",
            valor: valor,
            descricao: desc,
            chave: recebedorDoc == "—" ? recebedorNome : recebedorDoc,
            pagadorNome: store.nome,
            pagadorDoc: store.cpf,
            pagadorPSP: store.psp,
            recebedorNome: recebedorNome,
            recebedorDoc: recebedorDoc,
            recebedorPSP: recebedorBanco,
            idTransacao: Store.e2e(),
            dataHora: Date()
        )
        store.addComprovante(c)
        criado = c
        etapa = .feito
    }
}