import SwiftUI
import UniformTypeIdentifiers

/// Při prvním spuštění: kam ukládat úkoly.
struct UvodSlozkaView: View {
    @Environment(Denik.self) private var denik
    @Environment(\.dismiss) private var dismiss
    @State private var vybrat = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Image(systemName: "folder")
                        .font(.system(size: 44, weight: .thin))
                        .accessibilityHidden(true)
                    Text("Kam ukládat úkoly?")
                        .font(.title2.weight(.bold))
                    Text("Vyberte složku v iCloud Drive, například novou složku „Úkolníček“. Když stejnou složku vyberete i na druhém zařízení (iPhone, iPad), úkoly a rozvrh se mezi nimi budou samy doplňovat.")
                    Text("Každý úkol je ve složce jako samostatný soubor. Aplikace nic jiného neodesílá ani nesbírá.")
                        .foregroundStyle(.secondary)

                    Button {
                        vybrat = true
                    } label: {
                        Text("Vybrat složku")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(Styl.pozadi)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary))
                    }
                    .buttonStyle(.plain)

                    Button {
                        dismiss()
                    } label: {
                        Text("Zatím jen v tomto zařízení")
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.plain)

                    Text("Složku můžete vybrat nebo změnit kdykoli později v Nastavení.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(24)
            }
            .background(Styl.pozadi)
        }
        .tint(.primary)
        .fileImporter(isPresented: $vybrat, allowedContentTypes: [.folder]) { vysledek in
            if case .success(let url) = vysledek {
                denik.pouzijSlozku(url)
                dismiss()
            }
        }
    }
}
