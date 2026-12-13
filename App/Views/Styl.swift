import SwiftUI

/// Černobílý vzhled. Barvy jsou sémantické: v tmavém režimu bílá na černé, ve světlém naopak.
enum Styl {
    static let pozadi = Color(.systemBackground)
    /// Tenké linky karet a polí.
    static let linka = Color.primary.opacity(0.3)
}

/// Obrysový štítek s názvem předmětu.
struct PredmetStitek: View {
    let nazev: String

    var body: some View {
        Text(nazev)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .overlay(Capsule().stroke(Color.primary, lineWidth: 1))
            .accessibilityLabel("Předmět \(nazev)")
    }
}

/// Čip „Předmět“ / „Na kdy“. Vybraný je plný, nevybraný obrysový.
struct Cip: View {
    let text: String
    let vybrany: Bool

    var body: some View {
        Text(text)
            .font(.subheadline.weight(vybrany ? .semibold : .regular))
            .lineLimit(1)
            .padding(.horizontal, 14)
            .frame(minHeight: 44)
            .foregroundStyle(vybrany ? Styl.pozadi : Color.primary)
            .background(Capsule().fill(vybrany ? Color.primary : Color.clear))
            .overlay(Capsule().stroke(Styl.linka, lineWidth: vybrany ? 0 : 1))
            .contentShape(Capsule())
    }
}
