import SwiftUI

/// Spodní list s výběrem předmětu. Nahoře návrh podle rozvrhu.
struct PredmetVyberView: View {
    let vybrany: UUID?
    let navrh: RozvrhLogika.Navrh?
    let vyber: (UUID?) -> Void

    @Environment(Denik.self) private var denik
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                if let navrh {
                    Section {
                        radek(navrh.predmet.nazev, id: navrh.predmet.id, popis: navrh.popis)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 6)
                            .background(
                                RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary, lineWidth: 2)
                            )
                            .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4))
                    } header: {
                        Text("Navrženo podle rozvrhu")
                    }
                }
                Section {
                    ForEach(denik.predmety.filter { $0.id != navrh?.predmet.id }) { predmet in
                        radek(predmet.nazev, id: predmet.id)
                    }
                } header: {
                    Text(navrh == nil ? "Předměty" : "Další předměty")
                }
                Section {
                    radek("Bez předmětu", id: nil, tlumeny: true)
                } footer: {
                    NavigationLink {
                        RozvrhEditorView()
                    } label: {
                        Text("Upravit rozvrh a předměty")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Color.primary)
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .accessibilityIdentifier("predmet.upravitRozvrh")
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

    private func radek(_ nazev: String, id: UUID?, popis: String? = nil, tlumeny: Bool = false) -> some View {
        let jeVybrany = vybrany == id
        return Button {
            vyber(id)
            dismiss()
        } label: {
            HStack {
                Text(nazev)
                    .foregroundStyle(tlumeny ? Color.secondary : Color.primary)
                Spacer()
                if let popis {
                    Text(popis)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if jeVybrany {
                    Image(systemName: "checkmark")
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(popis.map { "\(nazev), \($0)" } ?? nazev)
        .accessibilityAddTraits(jeVybrany ? .isSelected : [])
    }
}
