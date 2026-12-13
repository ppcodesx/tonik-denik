import SwiftUI

/// Editor rozvrhu: předmět pro každou hodinu po dnech, hodiny, předměty a jejich časy.
/// Každá změna se ukládá hned.
struct RozvrhEditorView: View {
    @Environment(Denik.self) private var denik
    @Environment(\.dismiss) private var dismiss
    @State private var den: Den = Den(weekday: CasoveStitky.kalendar.component(.weekday, from: Cas.ted())) ?? .po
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

                ForEach(denik.rozvrh.hodiny) { hodina in
                    Picker(selection: vyberPredmetu(hodina: hodina.cislo)) {
                        Text("Volno").tag(UUID?.none)
                        ForEach(denik.predmety) { predmet in
                            Text(predmet.nazev).tag(UUID?.some(predmet.id))
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(hodina.cislo). hodina")
                            Text(hodina.zacatekText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .pickerStyle(.menu)
                }

                Button {
                    denik.zmenRozvrh { $0.pridejHodinu() }
                } label: {
                    Label("Přidat hodinu", systemImage: "plus")
                }
                if denik.rozvrh.hodiny.count > 1 {
                    Button {
                        denik.zmenRozvrh { $0.odeberPosledniHodinu() }
                    } label: {
                        Label("Odebrat poslední hodinu", systemImage: "minus")
                    }
                }
            } header: {
                Text("Hodiny: \(den.nazev)")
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

            Section {
                NavigationLink {
                    CasyHodinView()
                } label: {
                    LabeledContent("Časy hodin", value: "\(denik.rozvrh.delkaHodiny) min")
                }
            } header: {
                Text("Časy")
            }
        }
        .navigationTitle("Upravit rozvrh")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Hotovo") { dismiss() }
            }
        }
        .sheet(isPresented: $novyPredmet) {
            NavigationStack {
                PredmetEditView(predmet: nil)
            }
            .tint(.primary)
            .environment(denik)
        }
    }

    private func vyberPredmetu(hodina: Int) -> Binding<UUID?> {
        Binding(
            get: { denik.rozvrh.predmetId(den: den, hodina: hodina) },
            set: { id in denik.zmenRozvrh { $0.nastav(id, den: den, hodina: hodina) } }
        )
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

/// Délka hodiny a začátky jednotlivých hodin.
struct CasyHodinView: View {
    @Environment(Denik.self) private var denik
    @State private var prestavka = 10

    var body: some View {
        Form {
            Section {
                Stepper(value: delka, in: 20...90, step: 5) {
                    LabeledContent("Délka hodiny", value: "\(denik.rozvrh.delkaHodiny) min")
                }
            }
            Section {
                ForEach(denik.rozvrh.hodiny) { hodina in
                    DatePicker("\(hodina.cislo). hodina", selection: zacatek(hodina.cislo), displayedComponents: .hourAndMinute)
                }
            } header: {
                Text("Začátky hodin")
            }
            Section {
                Stepper(value: $prestavka, in: 0...30, step: 5) {
                    LabeledContent("Přestávka", value: "\(prestavka) min")
                }
                Button("Přepočítat podle 1. hodiny") {
                    denik.zmenRozvrh { r in
                        r.hodiny = Rozvrh.rozpocitejHodiny(
                            pocet: r.hodiny.count,
                            prvniZacatek: r.hodiny.first?.zacatek ?? 8 * 60,
                            delka: r.delkaHodiny,
                            prestavka: prestavka
                        )
                    }
                }
            } footer: {
                Text("Nastaví začátky všech hodin podle začátku 1. hodiny, délky hodiny a přestávky. Delší přestávku pak upravíte u konkrétní hodiny.")
            }
        }
        .environment(\.locale, Locale(identifier: "cs_CZ"))
        .navigationTitle("Časy hodin")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var delka: Binding<Int> {
        Binding(
            get: { denik.rozvrh.delkaHodiny },
            set: { nova in denik.zmenRozvrh { $0.delkaHodiny = nova } }
        )
    }

    private func zacatek(_ cislo: Int) -> Binding<Date> {
        let kalendar = CasoveStitky.kalendar
        return Binding(
            get: {
                let minuty = denik.rozvrh.hodina(cislo)?.zacatek ?? 8 * 60
                return kalendar.date(bySettingHour: minuty / 60, minute: minuty % 60, second: 0, of: Date()) ?? Date()
            },
            set: { datum in
                let c = kalendar.dateComponents([.hour, .minute], from: datum)
                let minuty = (c.hour ?? 0) * 60 + (c.minute ?? 0)
                denik.zmenRozvrh { r in
                    if let i = r.hodiny.firstIndex(where: { $0.cislo == cislo }) {
                        r.hodiny[i].zacatek = minuty
                    }
                }
            }
        )
    }
}
