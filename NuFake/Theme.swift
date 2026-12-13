import SwiftUI

// MARK: - Paleta e tipografia Nu

enum Nu {
    static let roxo = Color(red: 0x82 / 255, green: 0x0A / 255, blue: 0xD1 / 255)
    static let roxoEscuro = Color(red: 0x6A / 255, green: 0x08 / 255, blue: 0xAB / 255)
    static let roxoClaro = Color(red: 0xF3 / 255, green: 0xEA / 255, blue: 0xFB / 255)
    static let roxoBorda = Color(red: 0xE4 / 255, green: 0xD4 / 255, blue: 0xF5 / 255)
    static let circulo = Color(red: 0xEC / 255, green: 0xEC / 255, blue: 0xEC / 255)
    static let cardCinza = Color(red: 0xF2 / 255, green: 0xF2 / 255, blue: 0xF2 / 255)
    static let texto = Color(red: 0x1A / 255, green: 0x1A / 255, blue: 0x1A / 255)
    static let cinzaTexto = Color(red: 0x63 / 255, green: 0x63 / 255, blue: 0x63 / 255)
    static let borda = Color(red: 0xE6 / 255, green: 0xE6 / 255, blue: 0xE6 / 255)
}

// MARK: - Cabeçalho roxo (status bar fake do clone)

struct NuHeader: View {
    @StateObject private var store = Store.shared
    var titulo: String? = nil
    var mostrarVoltar: Bool = false
    var voltar: (() -> Void)? = nil
    var body: some View {
        VStack(spacing: 10) {
            HStack {
                if mostrarVoltar {
                    Button(action: { voltar?() }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 17, weight: .semibold))
                            .foregroundColor(.white)
                    }
                } else {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.white)
                        .padding(8)
                        .background(Circle().stroke(Color.white.opacity(0.9), lineWidth: 1.2))
                    Spacer()
                }
                HStack(spacing: 14) {
                    Button {
                        store.ocultarSaldo.toggle()
                        store.persist()
                    } label: {
                        Image(systemName: store.ocultarSaldo ? "eye.slash" : "eye")
                            .font(.system(size: 16))
                            .foregroundColor(.white)
                    }
                    Image(systemName: "questionmark.circle")
                    Image(systemName: "person.crop.circle.badge.plus")
                }
                .font(.system(size: 16))
                .foregroundColor(.white)
            }
            .padding(.horizontal, 16)
            if let titulo = titulo {
                HStack {
                    Text(titulo)
                        .font(.system(size: 26, weight: .bold))
                        .foregroundColor(.white)
                    Spacer()
                }
                .padding(.horizontal, 16)
            }
        }
        .padding(.top, 14)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background(Nu.roxo)
    }
}

// MARK: - Botão circular de ação rápida

struct CircleAction: View {
    let label: String
    let icon: String
    var badge: String? = nil
    var rot: Rota? = nil
    var action: () -> Void = {}
    @ViewBuilder
    var body: some View {
        let conteudo = VStack(spacing: 8) {
            ZStack(alignment: .topTrailing) {
                Circle()
                    .fill(Nu.circulo)
                    .frame(width: 56, height: 56)
                Image(systemName: icon)
                    .font(.system(size: 21, weight: .medium))
                    .foregroundColor(Nu.texto)
                if let badge = badge {
                    Text(badge)
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Nu.roxo))
                        .offset(x: 10, y: -4)
                }
            }
            Text(label)
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(Nu.texto)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(width: 78)
        }
        if let rot = rot {
            NavigationLink(value: rot) { conteudo }
                .buttonStyle(.plain)
        } else {
            Button(action: action) { conteudo }
                .buttonStyle(.plain)
        }
    }
}

// MARK: - Navegação flutuante (pill inferior)

enum NuTab: String, CaseIterable {
    case diaADia = "Dia a dia"
    case cobrancas = "Cobranças"
    case gestao = "Gestão"
}

struct FloatingNav: View {
    @Binding var selecao: NuTab
    var body: some View {
        HStack(spacing: 6) {
            ForEach(NuTab.allCases, id: \.self) { t in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) { selecao = t }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: t == .diaADia ? "arrow.up.arrow.down" : (t == .cobrancas ? "bubble.left.and.text.bubble.right.fill" : "chart.bar.fill"))
                            .font(.system(size: 15, weight: .semibold))
                        Text(t.rawValue)
                            .font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundColor(selecao == t ? Nu.roxo : Nu.cinzaTexto)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 8)
        .background(
            Capsule()
                .fill(Color.white)
                .shadow(color: Color.black.opacity(0.18), radius: 12, y: 4)
        )
        .padding(.horizontal, 14)
    }
}

// MARK: - Cartões de seção reutilizáveis

struct NuCard: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 16)
            .fill(Color.white)
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Nu.borda, lineWidth: 1))
    }
}

struct ChevronRow: View {
    let titulo: String
    var right: String? = nil
    var rightBold: Bool = false
    var rot: Rota? = nil
    var action: () -> Void = {}
    @ViewBuilder
    var body: some View {
        let linha = HStack {
            Text(titulo)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(Nu.texto)
            Spacer()
            if let right = right {
                Text(right)
                    .font(.system(size: rightBold ? 17 : 15, weight: rightBold ? .bold : .regular))
                    .foregroundColor(Nu.texto)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Nu.cinzaTexto)
        }
        if let rot = rot {
            NavigationLink(value: rot) { linha }
                .buttonStyle(.plain)
        } else {
            Button(action: action) { linha }
                .buttonStyle(.plain)
        }
    }
}

struct AvatarInicial: View {
    let nome: String
    var body: some View {
        let iniciais = nome.split(separator: " ").prefix(2).compactMap { $0.first }.map(String.init).joined()
        return Circle()
            .fill(Nu.circulo)
            .frame(width: 44, height: 44)
            .overlay(Text(iniciais.uppercased()).font(.system(size: 14, weight: .semibold)).foregroundColor(Nu.texto))
    }
}