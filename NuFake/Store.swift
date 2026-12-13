import Foundation
import SwiftUI

// MARK: - Modelos

struct Contato: Codable, Identifiable, Hashable {
    var id = UUID()
    var nome: String
    var doc: String
    var banco: String
    var favorito: Bool = false
}

struct Cartao: Codable, Identifiable, Hashable {
    var id = UUID()
    var nome: String
    var quatro: String
    var virtual: Bool
    var bloqueado: Bool = false
}

struct Comprovante: Codable, Identifiable, Hashable {
    var id = UUID()
    var tipo: String          // "Pix" | "TED" | "DOC"
    var valor: Double
    var descricao: String
    var chave: String
    var pagadorNome: String
    var pagadorDoc: String
    var pagadorPSP: String
    var recebedorNome: String
    var recebedorDoc: String
    var recebedorPSP: String
    var idTransacao: String
    var dataHora: Date
    var confirmado: Bool = true
}

struct Cobranca: Codable, Identifiable, Hashable {
    var id = UUID()
    var quem: String
    var valor: Double
    var vencimento: Date
    var paga: Bool = false
}

struct Caixinha: Codable, Identifiable, Hashable {
    var id = UUID()
    var nome: String
    var valor: Double
    var objetivo: Double
}

// MARK: - Store

final class Store: ObservableObject {
    static let shared = Store()
    private static let chavePadrao = "nufake.store.v1"

    @Published var nome: String
    @Published var cpf: String
    @Published var agencia: String
    @Published var conta: String
    @Published var saldo: Double
    @Published var fatura: Double
    @Published var limite: Double
    @Published var chavePix: String
    @Published var psp: String
    @Published var contatos: [Contato]
    @Published var cartoes: [Cartao]
    @Published var caixinhas: [Caixinha]
    @Published var comprovantes: [Comprovante]
    @Published var cobrancas: [Cobranca]
    @Published var chavesRegistradas: [String]
    @Published var logado: Bool
    @Published var pin: String
    @Published var faceIdAtivo: Bool
    @Published var ocultarSaldo: Bool

    private init() {
        if let data = UserDefaults.standard.data(forKey: Store.chavePadrao),
           let s = try? JSONDecoder().decode(Snapshot.self, from: data) {
            nome = s.nome; cpf = s.cpf; agencia = s.agencia; conta = s.conta
            saldo = s.saldo; fatura = s.fatura; limite = s.limite
            chavePix = s.chavePix; psp = s.psp
            contatos = s.contatos; cartoes = s.cartoes; caixinhas = s.caixinhas
            comprovantes = s.comprovantes; cobrancas = s.cobrancas; logado = s.logado
            chavesRegistradas = s.chavesRegistradas ?? []
            pin = s.pin ?? "1234"
            faceIdAtivo = s.faceIdAtivo ?? true
            ocultarSaldo = s.ocultarSaldo ?? false
        } else {
            let d = Store.padrao()
            nome = d.0; cpf = d.1; agencia = d.2; conta = d.3
            saldo = d.4; fatura = d.5; limite = d.6
            chavePix = d.7; psp = d.8
            contatos = d.9; cartoes = d.10; caixinhas = d.11
            comprovantes = d.12; cobrancas = d.13; logado = false
            chavesRegistradas = []
            pin = "1234"; faceIdAtivo = true; ocultarSaldo = false
        }
    }

    private struct Snapshot: Codable {
        var nome: String; var cpf: String; var agencia: String; var conta: String
        var saldo: Double; var fatura: Double; var limite: Double
        var chavePix: String; var psp: String
        var contatos: [Contato]; var cartoes: [Cartao]; var caixinhas: [Caixinha]
        var comprovantes: [Comprovante]; var cobrancas: [Cobranca]
        var chavesRegistradas: [String]?
        var logado: Bool
        var pin: String?
        var faceIdAtivo: Bool?
        var ocultarSaldo: Bool?
    }

    private static func padrao() -> (String, String, String, String, Double, Double, Double, String, String, [Contato], [Cartao], [Caixinha], [Comprovante], [Cobranca]) {
        let contatos = [
            Contato(nome: "Gabriel Silva", doc: "53.191.913", banco: "COOP SICREDI ALIANÇA", favorito: true),
            Contato(nome: "Carlito Cesar Silva", doc: "Medicamentos", banco: "CC CREDICITRUS", favorito: true),
            Contato(nome: "Isabella Lemos", doc: "IL", banco: "BANCO INTER", favorito: true),
            Contato(nome: "Gabriel Leal da Silva", doc: "53.191.913", banco: "Nubank"),
            Contato(nome: "Guilherme Balduino Tavora", doc: "57.490.182", banco: "Nubank"),
            Contato(nome: "Cristiana Maria Borges", doc: "61.987.393", banco: "Nubank"),
            Contato(nome: "Ana Carolina Torres Julio", doc: "AJ", banco: "Nubank")
        ]
        let cartoes = [
            Cartao(nome: "2seg", quatro: "0950", virtual: true),
            Cartao(nome: "Nu Empresas Físico", quatro: "3241", virtual: false)
        ]
        let caixinhas = [
            Caixinha(nome: "Reserva de emergência", valor: 500, objetivo: 5000),
            Caixinha(nome: "Impostos do trimestre", valor: 120, objetivo: 900)
        ]
        let agora = Date()
        let cobrancas = [
            Cobranca(quem: "Guilherme Balduino Tavora", valor: 120.0, vencimento: agora.addingTimeInterval(86400 * 3)),
            Cobranca(quem: "Cristiana Maria Borges", valor: 45.5, vencimento: agora.addingTimeInterval(-86400), paga: true),
            Cobranca(quem: "MERCADO SAO JOSE", valor: 89.9, vencimento: agora.addingTimeInterval(86400 * 7))
        ]
        return ("Gabriel Leal da Silva", "053.191.913-04", "0001", "12345-6",
                1.10, 1467.65, -7.33, "17981043860", "Nu Pagamentos S.A. (Nubank)",
                contatos, cartoes, caixinhas, [], cobrancas)
    }

    func persist() {
        let s = Snapshot(nome: nome, cpf: cpf, agencia: agencia, conta: conta,
                         saldo: saldo, fatura: fatura, limite: limite,
                         chavePix: chavePix, psp: psp,
                         contatos: contatos, cartoes: cartoes, caixinhas: caixinhas,
                         comprovantes: comprovantes, cobrancas: cobrancas,
                         chavesRegistradas: chavesRegistradas, logado: logado,
                         pin: pin, faceIdAtivo: faceIdAtivo, ocultarSaldo: ocultarSaldo)
        if let data = try? JSONEncoder().encode(s) {
            UserDefaults.standard.set(data, forKey: Store.chavePadrao)
        }
    }

    func resetTudo() {
        let d = Store.padrao()
        nome = d.0; cpf = d.1; agencia = d.2; conta = d.3
        saldo = d.4; fatura = d.5; limite = d.6
        chavePix = d.7; psp = d.8
        contatos = d.9; cartoes = d.10; caixinhas = d.11
        comprovantes = d.12; cobrancas = d.13
        chavesRegistradas = []
        pin = "1234"; faceIdAtivo = true; ocultarSaldo = false
        persist()
    }

    // MARK: - Mutations

    func addComprovante(_ c: Comprovante) {
        comprovantes.insert(c, at: 0)
        if c.tipo == "Pix" || c.tipo == "TED" || c.tipo == "DOC" {
            saldo = (saldo - c.valor).rounded(toPlace: 2)
        }
        persist()
    }

    func addContato(_ c: Contato) { contatos.append(c); persist() }
    func removeContato(_ c: Contato) { contatos.removeAll { $0.id == c.id }; persist() }

    func addCartao(_ c: Cartao) { cartoes.append(c); persist() }
    func removeCartao(_ c: Cartao) { cartoes.removeAll { $0.id == c.id }; persist() }
    func toggleBloqueio(_ c: Cartao) {
        if let i = cartoes.firstIndex(where: { $0.id == c.id }) { cartoes[i].bloqueado.toggle() }
        persist()
    }

    func addCaixinha(_ c: Caixinha) { caixinhas.append(c); persist() }
    func removeCaixinha(_ c: Caixinha) { caixinhas.removeAll { $0.id == c.id }; persist() }
    func depositarCaixinha(_ c: Caixinha, _ v: Double) {
        if let i = caixinhas.firstIndex(where: { $0.id == c.id }) {
            caixinhas[i].valor = (caixinhas[i].valor + v).rounded(toPlace: 2)
            saldo = (saldo - v).rounded(toPlace: 2)
        }
        persist()
    }

    func addCobranca(_ c: Cobranca) { cobrancas.insert(c, at: 0); persist() }
    func removeCobranca(_ c: Cobranca) { cobrancas.removeAll { $0.id == c.id }; persist() }
    func toggleCobranca(_ c: Cobranca) {
        if let i = cobrancas.firstIndex(where: { $0.id == c.id }) { cobrancas[i].paga.toggle() }
        persist()
    }

    // MARK: - Helpers

    static func moeda(_ v: Double) -> String {
        let f = NumberFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.numberStyle = .currency
        f.currencyCode = "BRL"
        f.maximumFractionDigits = 2
        f.minimumFractionDigits = 2
        return f.string(from: NSNumber(value: v)) ?? "R$ 0,00"
    }

    static func parseMoeda(_ txt: String) -> Double? {
        let limpo = txt.replacingOccurrences(of: "R$", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: ",", with: ".")
        return Double(limpo)
    }

    static func e2e() -> String {
        var s = "E"
        let chars = Array("0123456789")
        for _ in 0..<31 { s.append(chars.randomElement()!) }
        return s
    }

    static let dfDataHora: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "dd/MM/yyyy 'às' HH:mm:ss"
        return f
    }()

    static let dfData: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "dd/MM/yyyy"
        return f
    }()

    static let dfMesAno: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "pt_BR")
        f.dateFormat = "dd MMM yyyy, HH:mm"
        return f
    }()
}

extension Double {
    func rounded(toPlace places: Int) -> Double {
        let m = pow(10.0, Double(places))
        return (self * m).rounded() / m
    }
}