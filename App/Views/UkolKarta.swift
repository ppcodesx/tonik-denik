import SwiftUI

/// Karta úkolu v seznamu: kolečko pro splněno, štítek předmětu, text a šedý časový řádek.
struct UkolKarta: View {
    let ukol: Ukol
    let predmet: Predmet?
    let ted: Date
    let prepni: () -> Void
    let otevri: () -> Void
    /// Úkol je otevřený vpravo (iPad).
    var vybrany = false

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Button(action: prepni) {
                Image(systemName: ukol.splneno ? "checkmark.circle.fill" : "circle")
                    .font(.title2.weight(.light))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(ukol.splneno ? "Splněno" : "Nesplněno")
            .accessibilityHint(ukol.splneno ? "Klepnutím vrátíte mezi nesplněné" : "Klepnutím označíte jako splněné")

            Button(action: otevri) {
                VStack(alignment: .leading, spacing: 6) {
                    if let predmet {
                        PredmetStitek(nazev: predmet.nazev)
                    }
                    Text(ukol.text)
                        .font(.body)
                        .multilineTextAlignment(.leading)
                    Text(CasoveStitky.meta(ukol, ted: ted))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 10)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Otevře úkol k úpravě")
            .accessibilityAddTraits(vybrany ? .isSelected : [])
        }
        .padding(.leading, 4)
        .padding(.trailing, 12)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .stroke(vybrany ? Color.primary : Styl.linka, lineWidth: vybrany ? 2 : 1)
        )
        .opacity(ukol.splneno ? 0.45 : 1)
    }
}
