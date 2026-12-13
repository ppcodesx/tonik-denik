import SwiftUI

/// Vybraná hodina v editoru (den + číslo hodiny).
struct VyberHodiny: Identifiable, Hashable {
    let den: Den
    let cislo: Int
    var id: String { "\(den.rawValue)-\(cislo)" }
}

/// Editor rozvrhu: po dnech seznam hodin s předmětem a časem. Klepnutím se hodina upraví.
/// Každá změna se ukládá hned.
struct RozvrhEditorView: View {
    @Environment(Denik.self) private var denik
    @Environment(\.dismiss) private var dismiss
    @State private var den: Den = Den(weekday: CasoveStitky.kalendar.component(.weekday, from: Cas.ted())) ?? .po
    @State private var upravovana: VyberHodiny?
    @State private var novyPredmet = false

    var body: some View {
        Form {
            Section {
                Picker("Den", selection: $den) {
                    ForEach(Den.allCases) { den in
                        Text(den.zkratka)
                            .accessibilityLabel(den.nazev)
                            .tag(den)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("editor.den")

                ForEach(denik.rozvrh.lekce(den: den)) { lekce in
                    Button {
                        upravovana = VyberHodiny(den: den, cislo: lekce.cislo)
                    } label: {
                        radek(lekce)
                    }
                    .accessibilityIdentifier("editor.hodina.\(lekce.cislo)")
                }

                Button {
                    var nova: Hodina?
                    denik.zmenRozvrh { nova = $0.pridejHodinu() }
                    if let nova {
                        upravovana = VyberHodiny(den: den, cislo: nova.cislo)
                    }
                } label: {
                    Label("Přidat hodinu", systemImage: "plus")
                }
                .accessibilityIdentifier("editor.pridatHodinu")
                if denik.rozvrh.hodiny.count > 1 {
                    Button {
                        denik.zmenRozvrh { $0.odeberPosledniHodinu() }
                    } label: {
                        Label("Odebrat poslední hodinu", systemImage: "minus")
                    }
                }
            } header: {
                Text("Hodiny: \(den.nazev)")
            } footer: {
                Text("Klepnutím na hodinu nastavíte předmět a čas od do. Čas platí pro všechny dny, pokud nezapnete „Jiný čas jen v tento den“.")
            }

            Section {
                ForEach(denik.predmety) { predmet in
                    NavigationLink {
                        PredmetEditView(predmet: predmet)
                    } label: {
                        HStack {
                            Text(predmet.nazev)
                            Spacer()
                            Text(predmet.zkratka)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Button {
                    novyPredmet = true
                } label: {
                    Label("Přidat předmět", systemImage: "plus")
                }
                .accessibilityIdentifier("editor.pridatPredmet")
            } header: {
                Text("Předměty")
            }
        }
        .navigationTitle("Upravit rozvrh")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Hotovo") { dismiss() }
            }
        }
        .sheet(item: $upravovana) { vyber in
            NavigationStack {
                HodinaEditView(den: vyber.den, cislo: vyber.cislo, rozvrh: denik.rozvrh)
            }
            .tint(.primary)
            .environment(denik)
        }
        .sheet(isPresented: $novyPredmet) {
            NavigationStack {
                PredmetEditView(predmet: nil)
            }
            .tint(.primary)
            .environment(denik)
        }
    }

    private func radek(_ lekce: Lekce) -> some View {
        let predmet = denik.rozvrh.predmet(lekce.predmetId)
        return HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text("\(lekce.cislo). hodina")
                    .foregroundStyle(Color.primary)
                Text(lekce.rozsahText + (lekce.vlastniCas ? " (jen tento den)" : ""))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(predmet?.nazev ?? "Volno")
                .foregroundStyle(predmet == nil ? Color.secondary : Color.primary)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// Úprava jedné hodiny v jeden den: předmět a čas od do.
struct HodinaEditView: View {
    let den: Den
    let cislo: Int

    @Environment(Denik.self) private var denik
    @Environment(\.dismiss) private var dismiss
    @State private var predmetId: UUID?
    @State private var zacatek: Date
    @State private var konec: Date
    @State private var jenTentoDen: Bool

    private static var kalendar: Calendar { CasoveStitky.kalendar }

    init(den: Den, cislo: Int, rozvrh: Rozvrh) {
        self.den = den
        self.cislo = cislo
        let lekce = rozvrh.lekce(den: den, hodina: cislo)
        _predmetId = State(initialValue: lekce?.predmetId)
        _zacatek = State(initialValue: Self.datum(lekce?.zacatek ?? 8 * 60))
        _konec = State(initialValue: Self.datum(lekce?.konec ?? 8 * 60 + Hodina.vychoziDelka))
        _jenTentoDen = State(initialValue: lekce?.vlastniCas ?? false)
    }

    private static func datum(_ minuty: Int) -> Date {
        kalendar.date(bySettingHour: minuty / 60, minute: minuty % 60, second: 0, of: Date()) ?? Date()
    }

    private static func minuty(_ datum: Date) -> Int {
        let c = kalendar.dateComponents([.hour, .minute], from: datum)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    private var casJeSpravne: Bool {
        Self.minuty(konec) > Self.minuty(zacatek)
    }

    var body: some View {
        Form {
            Section {
                Picker("Předmět", selection: $predmetId) {
                    Text("Volno").tag(UUID?.none)
                    ForEach(denik.predmety) { predmet in
                        Text(predmet.nazev).tag(UUID?.some(predmet.id))
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("hodina.predmet")
            }
            Section {
                DatePicker("Od", selection: $zacatek, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier("hodina.od")
                DatePicker("Do", selection: $konec, displayedComponents: .hourAndMinute)
                    .accessibilityIdentifier("hodina.do")
                Toggle("Jiný čas jen v tento den", isOn: $jenTentoDen)
                    .disabled(predmetId == nil)
                    .accessibilityIdentifier("hodina.jenTentoDen")
            } header: {
                Text("Čas")
            } footer: {
                if !casJeSpravne {
                    Text("Konec hodiny musí být později než začátek.")
                } else if jenTentoDen {
                    Text("Čas se změní jen pro \(den.nazev). Ostatní dny zůstanou podle společného času.")
                } else {
                    Text("Čas se změní pro \(cislo). hodinu ve všech dnech, kde nemá vlastní čas.")
                }
            }
        }
        .environment(\.locale, Locale(identifier: "cs_CZ"))
        .navigationTitle("\(cislo). hodina, \(den.nazev)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Zrušit") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Uložit", action: ulozit)
                    .disabled(!casJeSpravne)
                    .accessibilityIdentifier("hodina.ulozit")
            }
        }
        .onChange(of: predmetId) { _, novy in
            if novy == nil { jenTentoDen = false }
        }
    }

    private func ulozit() {
        let od = Self.minuty(zacatek)
        let do_ = Self.minuty(konec)
        denik.zmenRozvrh {
            $0.nastavHodinu(den: den, cislo: cislo, predmetId: predmetId,
                            zacatek: od, konec: do_, jenTentoDen: jenTentoDen)
        }
        dismiss()
    }
}

/// Nový předmět nebo úprava (přejmenování, zkratka, smazání).
struct PredmetEditView: View {
    let predmet: Predmet?

    @Environment(Denik.self) private var denik
    @Environment(\.dismiss) private var dismiss
    @State private var nazev: String
    @State private var zkratka: String
    @State private var potvrditSmazani = false

    init(predmet: Predmet?) {
        self.predmet = predmet
        _nazev = State(initialValue: predmet?.nazev ?? "")
        _zkratka = State(initialValue: predmet?.zkratka ?? "")
    }

    private var cistyNazev: String {
        nazev.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var duplicita: Bool {
        guard let jiny = denik.rozvrh.predmet(nazev: cistyNazev) else { return false }
        return jiny.id != predmet?.id
    }

    var body: some View {
        Form {
            Section {
                TextField("Název předmětu", text: $nazev)
                    .accessibilityIdentifier("predmet.nazev")
                TextField("Zkratka v rozvrhu", text: $zkratka)
                    .accessibilityIdentifier("predmet.zkratka")
            } footer: {
                if duplicita {
                    Text("Předmět s tímto názvem už existuje.")
                } else {
                    Text("Zkratka se zobrazuje v mřížce rozvrhu. Když ji nevyplníte, vytvoří se sama.")
                }
            }
            if predmet != nil {
                Section {
                    Button {
                        potvrditSmazani = true
                    } label: {
                        Label("Smazat předmět", systemImage: "trash")
                    }
                }
            }
        }
        .navigationTitle(predmet == nil ? "Nový předmět" : "Upravit předmět")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if predmet == nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zrušit") { dismiss() }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Uložit", action: ulozit)
                    .disabled(cistyNazev.isEmpty || duplicita)
                    .accessibilityIdentifier("predmet.ulozit")
            }
        }
        .confirmationDialog("Smazat předmět \(nazev)?", isPresented: $potvrditSmazani, titleVisibility: .visible) {
            Button("Smazat", role: .destructive) {
                if let predmet {
                    denik.zmenRozvrh { $0.smazPredmet(predmet.id) }
                }
                dismiss()
            }
        } message: {
            Text("Předmět zmizí z rozvrhu. Úkoly zůstanou, jen bez štítku předmětu.")
        }
    }

    private func ulozit() {
        let cistaZkratka = zkratka.trimmingCharacters(in: .whitespacesAndNewlines)
        if var upraveny = predmet {
            upraveny.nazev = cistyNazev
            upraveny.zkratka = cistaZkratka.isEmpty ? Predmet.navrhniZkratku(cistyNazev) : cistaZkratka
            denik.zmenRozvrh { $0.upravPredmet(upraveny) }
        } else {
            denik.zmenRozvrh { rozvrh in
                _ = rozvrh.pridejPredmet(nazev: cistyNazev, zkratka: cistaZkratka)
            }
        }
        dismiss()
    }
}

