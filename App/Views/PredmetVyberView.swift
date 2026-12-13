import SwiftUI

/// Spodní list s výběrem předmětu.
struct PredmetVyberView: View {
    let predmety: [Predmet]
    @Binding var vybrany: UUID?
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(predmety) { predmet in
                        radek(predmet.nazev, vybrano: vybrany == predmet.id) { vybrany = predmet.id }
                    }
                } header: {
                    Text("Předměty")
                }
                Section {
                    radek("Bez předmětu", vybrano: vybrany == nil, tlumeny: true) { vybrany = nil }
                } footer: {
                    Text("Návrh předmětu podle rozvrhu přibude spolu s rozvrhem.")
                }
            }
            .navigationTitle("Vyber předmět")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zavřít") { dismiss() }
                }
            }
        }
        .tint(.primary)
    }

    private func radek(
        _ nazev: String,
        vybrano: Bool,
        tlumeny: Bool = false,
        akce: @escaping () -> Void
    ) -> some View {
        Button {
            akce()
            dismiss()
        } label: {
            HStack {
                Text(nazev)
                    .foregroundStyle(tlumeny ? Color.secondary : Color.primary)
                Spacer()
                if vybrano {
                    Image(systemName: "checkmark")
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(vybrano ? .isSelected : [])
    }
}
