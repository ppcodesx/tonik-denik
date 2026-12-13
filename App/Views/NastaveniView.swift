import SwiftUI
import UniformTypeIdentifiers

struct NastaveniView: View {
    @Environment(Denik.self) private var denik
    @AppStorage("diktovani.jazyk") private var jazyk = "cs-CZ"
    @State private var rezim: VyberSouboru = .csv
    @State private var zobrazitVyber = false
    @State private var nahled: CSVNahled?

    enum VyberSouboru {
        case csv, slozka

        var typy: [UTType] {
            switch self {
            case .csv: return [.commaSeparatedText, .plainText, .text]
            case .slozka: return [.folder]
            }
        }
    }

    var body: some View {
        Form {
            Section("Rozvrh") {
                NavigationLink("Upravit rozvrh") {
                    RozvrhEditorView()
                }
                .accessibilityIdentifier("nastaveni.upravitRozvrh")
                Button {
                    rezim = .csv
                    zobrazitVyber = true
                } label: {
                    HStack {
                        Text("Importovat z CSV")
                        Spacer()
                        Image(systemName: "square.and.arrow.down")
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                }
                .accessibilityIdentifier("nastaveni.importCSV")
            }
            Section {
                LabeledContent("Složka", value: denik.nazevSlozky ?? "jen v tomto zařízení")
                    .accessibilityIdentifier("nastaveni.slozka")
                if let problem = denik.chybaSlozky {
                    Text(problem)
                        .font(.footnote)
                }
                Button {
                    rezim = .slozka
                    zobrazitVyber = true
                } label: {
                    Text(denik.nazevSlozky == nil ? "Vybrat složku…" : "Změnit složku…")
                }
                .accessibilityIdentifier("nastaveni.vybratSlozku")
                if denik.nazevSlozky != nil {
                    TimelineView(.periodic(from: .now, by: 15)) { _ in
                        LabeledContent("Poslední synchronizace", value: posledniSynchronizace)
                    }
                    if denik.stahuje > 0 {
                        LabeledContent("Stahuje se z iCloudu", value: "\(denik.stahuje)")
                    }
                    Button("Synchronizovat teď") { denik.obnov() }
                }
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
        .fileImporter(
            isPresented: $zobrazitVyber,
            allowedContentTypes: rezim.typy
        ) { vysledek in
            switch vysledek {
            case .success(let url):
                if rezim == .slozka {
                    denik.pouzijSlozku(url)
                } else {
                    nahled = CSVNahled(nazevSouboru: url.lastPathComponent, vysledek: nactiCSV(url))
                }
            case .failure(let chyba):
                denik.chyba = "Soubor se nepodařilo otevřít. \(chyba.localizedDescription)"
            }
        }
        .sheet(item: $nahled) { nahled in
            CSVNahledView(nahled: nahled)
                .environment(denik)
        }
    }

    private func nactiCSV(_ url: URL) -> RozvrhCSV.Vysledek {
        let pristup = url.startAccessingSecurityScopedResource()
        defer { if pristup { url.stopAccessingSecurityScopedResource() } }
        do {
            return RozvrhCSV.nacti(data: try Data(contentsOf: url))
        } catch {
            return RozvrhCSV.Vysledek(chyby: [.init(cisloRadku: 0, popis: "Soubor nejde přečíst. \(error.localizedDescription)")])
        }
    }

    private var posledniSynchronizace: String {
        guard let kdy = denik.posledniSynchronizace else { return "zatím nebyla" }
        let vterin = Cas.ted().timeIntervalSince(kdy)
        if vterin < 60 { return "právě teď" }
        let formatovac = RelativeDateTimeFormatter()
        formatovac.locale = Locale(identifier: "cs_CZ")
        formatovac.unitsStyle = .full
        return formatovac.localizedString(for: kdy, relativeTo: Cas.ted())
    }

    private var verze: String {
        let info = Bundle.main.infoDictionary
        let verze = info?["CFBundleShortVersionString"] as? String ?? "?"
        let sestaveni = info?["CFBundleVersion"] as? String ?? "?"
        return "\(verze) (\(sestaveni))"
    }
}

struct CSVNahled: Identifiable {
    let id = UUID()
    let nazevSouboru: String
    let vysledek: RozvrhCSV.Vysledek
}

/// Náhled importu: chyby s čísly řádků, nebo shrnutí a potvrzení. Do potvrzení se nic nemění.
struct CSVNahledView: View {
    let nahled: CSVNahled

    @Environment(Denik.self) private var denik
    @Environment(\.dismiss) private var dismiss

    private var vysledek: RozvrhCSV.Vysledek { nahled.vysledek }

    var body: some View {
        NavigationStack {
            List {
                if vysledek.jeBezChyb {
                    Section {
                        LabeledContent("Soubor", value: nahled.nazevSouboru)
                        LabeledContent("Hodin v rozvrhu", value: "\(vysledek.radky.count)")
                        let nove = RozvrhCSV.novePredmety(vysledek, v: denik.rozvrh)
                        if !nove.isEmpty {
                            LabeledContent("Nové předměty", value: nove.joined(separator: ", "))
                        }
                    } footer: {
                        Text("Import nahradí celý současný rozvrh. Úkoly se nezmění.")
                    }
                } else {
                    Section {
                        ForEach(vysledek.chyby) { chyba in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(chyba.cisloRadku > 0 ? "Řádek \(chyba.cisloRadku)" : "Soubor")
                                    .font(.subheadline.weight(.semibold))
                                Text(chyba.popis)
                                    .font(.subheadline)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    } header: {
                        Text("Chyby v souboru: \(vysledek.chyby.count)")
                    } footer: {
                        Text("Opravte soubor a importujte ho znovu. Rozvrh zůstal beze změny.")
                    }
                }
                Section {
                    Text("den;hodina;predmet\nPo;1;Český jazyk\nPo;2;Matematika\nÚt;1;Angličtina")
                        .font(.system(.footnote, design: .monospaced))
                } header: {
                    Text("Formát souboru")
                } footer: {
                    Text("Kódování UTF-8, oddělovač středník. Dny Po, Út, St, Čt, Pá (i bez diakritiky).")
                }
            }
            .navigationTitle("Import rozvrhu")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zrušit") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Importovat") {
                        denik.zmenRozvrh { RozvrhCSV.pouzij(vysledek, na: &$0) }
                        dismiss()
                    }
                    .disabled(!vysledek.jeBezChyb)
                }
            }
        }
        .tint(.primary)
    }
}
