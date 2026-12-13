import SwiftUI

struct NastaveniView: View {
    @AppStorage("diktovani.jazyk") private var jazyk = "cs-CZ"

    var body: some View {
        Form {
            Section("Rozvrh") {
                LabeledContent("Upravit rozvrh", value: "připravujeme")
                LabeledContent("Importovat z CSV", value: "připravujeme")
            }
            Section {
                LabeledContent("Složka", value: "jen v tomto zařízení")
                LabeledContent("Poslední synchronizace", value: "zatím nebyla")
            } header: {
                Text("Úložiště a synchronizace")
            } footer: {
                Text("Složku vyberete jednou na každém zařízení. Každý úkol je jeden soubor, takže iPhone a iPad se doplňují.")
            }
            Section("Diktování") {
                Picker("Výchozí jazyk", selection: $jazyk) {
                    Text("Čeština").tag("cs-CZ")
                    Text("Angličtina").tag("en-US")
                }
            }
            Section {
                LabeledContent("Verze", value: verze)
            }
        }
        .navigationTitle("Nastavení")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var verze: String {
        let info = Bundle.main.infoDictionary
        let verze = info?["CFBundleShortVersionString"] as? String ?? "?"
        let sestaveni = info?["CFBundleVersion"] as? String ?? "?"
        return "\(verze) (\(sestaveni))"
    }
}
