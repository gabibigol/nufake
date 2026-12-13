import SwiftUI

// MARK: - Campos de edição reutilizáveis

struct CampoTexto: View {
    let rotulo: String
    @Binding var texto: String
    var aoMudar: () -> Void = {}
    var body: some View {
        HStack {
            Text(rotulo)
                .font(.system(size: 14)).foregroundColor(Nu.cinzaTexto)
            Spacer(minLength: 12)
            TextField("", text: $texto)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 14))
                .autocorrectionDisabled()
                .onChange(of: texto) { _ in aoMudar() }
        }
    }
}

struct CampoNumero: View {
    let rotulo: String
    @Binding var valor: Double
    var aoMudar: () -> Void = {}
    @State private var txt = ""
    var body: some View {
        HStack {
            Text(rotulo)
                .font(.system(size: 14)).foregroundColor(Nu.cinzaTexto)
            Spacer(minLength: 12)
            TextField("0,00", text: $txt)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .font(.system(size: 14, weight: .semibold))
                .onAppear { txt = limpar(Store.moeda(valor)) }
                .onChange(of: txt) { novo in
                    if let v = Store.parseMoeda(novo), v != valor {
                        valor = v
                        aoMudar()
                    }
                }
        }
    }
    private func limpar(_ s: String) -> String {
        s.replacingOccurrences(of: "R$", with: "").trimmingCharacters(in: .whitespaces)
    }
}

struct Linha: View {
    let t: String
    let icon: String
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 15)).foregroundColor(Nu.roxo)
                .frame(width: 22)
            Text(t)
                .font(.system(size: 14)).foregroundColor(Nu.texto)
            Spacer()
            Image(systemName: "chevron.right")
                .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
        }
    }
}

// MARK: - Editar tudo

struct EditarView: View {
    @StateObject private var store = Store.shared
    @State private var mostrarNovoContato = false
    @State private var novoVirtual = false
    @State private var novoFisico = false
    @State private var reset = false

    var body: some View {
        VStack(spacing: 0) {
            NuHeader(titulo: "Editar tudo", mostrarVoltar: true)
            Form {
                Section("Conta") {
                    CampoTexto(rotulo: "Nome", texto: $store.nome, aoMudar: { store.persist() })
                    CampoTexto(rotulo: "CPF/CNPJ", texto: $store.cpf, aoMudar: { store.persist() })
                    CampoTexto(rotulo: "Agência", texto: $store.agencia, aoMudar: { store.persist() })
                    CampoTexto(rotulo: "Conta", texto: $store.conta, aoMudar: { store.persist() })
                    CampoNumero(rotulo: "Saldo", valor: $store.saldo, aoMudar: { store.persist() })
                    CampoNumero(rotulo: "Fatura atual", valor: $store.fatura, aoMudar: { store.persist() })
                    CampoNumero(rotulo: "Limite disponível", valor: $store.limite, aoMudar: { store.persist() })
                }

                Section("Pix") {
                    CampoTexto(rotulo: "Chave Pix", texto: $store.chavePix, aoMudar: { store.persist() })
                    CampoTexto(rotulo: "PSP / banco", texto: $store.psp, aoMudar: { store.persist() })
                    NavigationLink(value: Rota.chaves) { Linha(t: "Registrar ou trazer chaves", icon: "key.fill") }
                }

                Section("Contatos") {
                    ForEach(store.contatos) { c in
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.nome).font(.system(size: 14, weight: .semibold)).foregroundColor(Nu.texto)
                                Text(c.doc + " · " + c.banco).font(.system(size: 11)).foregroundColor(Nu.cinzaTexto)
                            }
                            Spacer()
                            Button {
                                store.removeContato(c)
                            } label: {
                                Image(systemName: "trash").font(.system(size: 14)).foregroundColor(.red.opacity(0.7))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button {
                        mostrarNovoContato = true
                    } label: {
                        Label("Adicionar contato", systemImage: "plus")
                            .font(.system(size: 14, weight: .semibold)).foregroundColor(Nu.roxo)
                    }
                }

                Section("Cartões") {
                    ForEach(store.cartoes) { c in
                        HStack(spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(c.nome).font(.system(size: 14, weight: .semibold)).foregroundColor(Nu.texto)
                                Text(".... \(c.quatro) · \(c.virtual ? "virtual" : "físico")").font(.system(size: 11)).foregroundColor(Nu.cinzaTexto)
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { c.bloqueado },
                                set: { _ in store.toggleBloqueio(c) }
                            ))
                            .labelsHidden()
                            .scaleEffect(0.8)
                            Button {
                                store.removeCartao(c)
                            } label: {
                                Image(systemName: "trash").font(.system(size: 14)).foregroundColor(.red.opacity(0.7))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    Button {
                        novoVirtual = true
                    } label: {
                        Label("Criar cartão virtual", systemImage: "plus")
                            .font(.system(size: 14, weight: .semibold)).foregroundColor(Nu.roxo)
                    }
                    Button {
                        novoFisico = true
                    } label: {
                        Label("Criar cartão físico", systemImage: "plus.rectangle.on.rectangle")
                            .font(.system(size: 14, weight: .semibold)).foregroundColor(Nu.roxo)
                    }
                }

                Section("More money stuff") {
                    NavigationLink(value: Rota.caixinhas) { Linha(t: "Caixinhas", icon: "archivebox.fill") }
                    NavigationLink(value: Rota.limites) { Linha(t: "Limites e empréstimos", icon: "slider.horizontal.3") }
                    NavigationLink(value: Rota.historico) { Linha(t: "Comprovantes emitidos", icon: "doc.text.fill") }
                }

                Section("Segurança") {
                    Toggle(isOn: Binding(
                        get: { store.faceIdAtivo },
                        set: { store.faceIdAtivo = $0; store.persist() }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Proteção de Acesso ao App").font(.system(size: 14)).foregroundColor(Nu.texto)
                            Text("Face ID a cada abertura do app (como no Nubank real)").font(.system(size: 11)).foregroundColor(Nu.cinzaTexto)
                        }
                    }
                    .tint(Nu.roxo)
                    HStack {
                        Text("Senha de 4 dígitos").font(.system(size: 14)).foregroundColor(Nu.cinzaTexto)
                        Spacer()
                        TextField("1234", text: Binding(
                            get: { store.pin },
                            set: { novo in
                                let limpo = novo.filter { $0.isNumber }
                                if limpo.count <= 4 { store.pin = limpo }
                                store.persist()
                            }
                        ))
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .font(.system(size: 14, weight: .semibold))
                        .frame(width: 90)
                    }
                }

                Section("Dados") {
                    Button("Restaurar tudo (padrão do print)") { reset = true }
                        .foregroundColor(Nu.texto)
                    Button("Sair da conta") {
                        store.logado = false
                        store.persist()
                    }
                    .foregroundColor(.red)
                }
            }
        }
        .background(Color.white.ignoresSafeArea())
        .sheet(isPresented: $mostrarNovoContato) { NovoContatoSheet() }
        .sheet(isPresented: $novoVirtual) { NovoCartaoSheet(virtual: true) }
        .sheet(isPresented: $novoFisico) { NovoCartaoSheet(virtual: false) }
        .confirmationDialog("Restaurar tudo?", isPresented: $reset, titleVisibility: .visible) {
            Button("Restaurar padrão do print", role: .destructive) { store.resetTudo() }
            Button("Cancelar", role: .cancel) {}
        } message: {
            Text("Volta saldo, fatura, limites, contatos, cartões, caixinhas e cobranças ao padrão. Comprovantes também.")
        }
    }
}

struct NovoContatoSheet: View {
    @Environment(\.dismiss) private var dismiss
    @StateObject private var store = Store.shared
    @State private var nome = ""
    @State private var doc = ""
    @State private var banco = "Nubank"
    @State private var favorito = false

    var body: some View {
        VStack(spacing: 14) {
            Text("Novo contato").font(.system(size: 20, weight: .bold))
            TextField("Nome", text: $nome).padding(12).background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            TextField("CPF/CNPJ ou identificador", text: $doc).padding(12).background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            TextField("Banco", text: $banco).padding(12).background(RoundedRectangle(cornerRadius: 10).fill(Nu.cardCinza))
            Toggle("Favorito (aparece em 'Você sempre costuma pagar')", isOn: $favorito)
                .font(.system(size: 12)).foregroundColor(Nu.cinzaTexto)
            Button {
                store.addContato(Contato(nome: nome.isEmpty ? "Novo contato" : nome, doc: doc, banco: banco, favorito: favorito))
                dismiss()
            } label: {
                Text("Adicionar")
                    .font(.system(size: 16, weight: .bold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 13)
                    .background(Capsule().fill(Nu.roxo))
            }
            Button("Cancelar") { dismiss() }.font(.system(size: 14)).foregroundColor(Nu.cinzaTexto)
        }
        .padding(20)
    }
}