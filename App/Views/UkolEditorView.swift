import SwiftUI

/// Nový úkol nebo úprava existujícího.
struct UkolEditorView: View {
    let puvodni: Ukol?
    /// Na iPadu je editor v pravém sloupci: místo zavření obrazovky se zavolá tato akce.
    var naZavreni: (() -> Void)?

    @Environment(Denik.self) private var denik
    @Environment(\.dismiss) private var dismiss
    @AppStorage("diktovani.jazyk") private var vychoziJazyk = "cs-CZ"

    @State private var text: String
    @State private var vytvoreno: Date?
    @State private var predmetId: UUID?
    @State private var termin: Date?
    @State private var jazyk: String?
    @State private var vyberPredmetu = false
    @State private var vyberData = false
    @State private var zvoleneDatum = Cas.ted()
    /// Termín nastavil uživatel ručně, výběr předmětu ho už nepřepíše.
    @State private var terminRucne = false
    @State private var potvrditZruseni = false
    /// Nabídka konceptu už byla přijata nebo odmítnuta.
    @State private var konceptVyrizen = false
    @State private var diktovani = Diktovani()
    @State private var pulz = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openURL) private var openURL
    @FocusState private var psani: Bool

    init(ukol: Ukol?, naZavreni: (() -> Void)? = nil) {
        puvodni = ukol
        self.naZavreni = naZavreni
        _text = State(initialValue: ukol?.text ?? "")
        _vytvoreno = State(initialValue: ukol?.vytvoreno)
        _predmetId = State(initialValue: ukol?.predmetId)
        _termin = State(initialValue: ukol?.termin)
        _terminRucne = State(initialValue: ukol?.termin != nil)
    }

    private var cistyText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var jeCestina: Bool {
        (jazyk ?? vychoziJazyk) != "en-US"
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                if let koncept = nabizenyKoncept {
                    nabidkaKonceptu(koncept)
                }
                pole
                if diktovani.bezi {
                    Label("Poslouchám. Diktování ukončíte klepnutím na mikrofon.", systemImage: "waveform")
                        .font(.footnote)
                        .accessibilityIdentifier("editor.posloucham")
                }
                Text(vytvoreno.map { "Napsáno " + CasoveStitky.datumCas($0) } ?? " ")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("editor.cas")

                HStack(spacing: 8) {
                    predmetCip
                    terminCip
                }

                HStack(spacing: 10) {
                    mikrofon
                    prepinacJazyka
                    tlacitkoUlozit
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .background(Styl.pozadi)
            .navigationTitle(puvodni == nil ? "Nový úkol" : "Upravit úkol")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zrušit") { zrusit() }
                        .accessibilityIdentifier("editor.zrusit")
                }
            }
            .onAppear {
                if puvodni == nil { psani = true }
            }
            .onDisappear {
                diktovani.zastav()
            }
            .onChange(of: scenePhase) { _, faze in
                // Při odchodu do pozadí diktování ukončit.
                if faze != .active { diktovani.zastav() }
            }
            .alert(
                "Diktování",
                isPresented: Binding(get: { diktovani.problem != nil }, set: { if !$0 { diktovani.problem = nil } })
            ) {
                if diktovani.problem?.vedeDoNastaveni == true {
                    Button("Otevřít Nastavení") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
                Button("OK", role: .cancel) {}
            } message: {
                Text(diktovani.problem?.zprava ?? "")
            }
            .onChange(of: text) { _, novy in
                // Čas zápisu se vyplní při prvním znaku a už se nemění.
                if vytvoreno == nil, !novy.isEmpty {
                    vytvoreno = Cas.ted().naSekundy
                }
            }
            .task(id: KonceptKlic(text: text, predmetId: predmetId, termin: termin)) {
                // Rozepsaný nový úkol se průběžně ukládá, aby šlo pokračovat na jiném zařízení.
                guard puvodni == nil, !cistyText.isEmpty else { return }
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                ulozKoncept()
            }
            .confirmationDialog("Zahodit rozepsaný úkol?", isPresented: $potvrditZruseni, titleVisibility: .visible) {
                Button("Zahodit", role: .destructive) {
                    denik.smazKoncept()
                    zavri()
                }
                Button("Ponechat rozepsaný") {
                    ulozKoncept()
                    zavri()
                }
                Button("Pokračovat v psaní", role: .cancel) {}
            } message: {
                Text("Rozepsaný úkol můžete ponechat a dokončit později, i na jiném zařízení.")
            }
            .sheet(isPresented: $vyberPredmetu) {
                PredmetVyberView(vybrany: predmetId, navrh: denik.logika.navrh(ted: Cas.ted())) { id in
                    vyberPredmet(id)
                }
                .presentationDetents([.medium, .large])
                .environment(denik)
            }
            .sheet(isPresented: $vyberData) {
                vyberDataList
            }
        }
        .tint(.primary)
    }

    // MARK: - Části

    private var pole: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $text)
                .focused($psani)
                .font(.body)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .accessibilityIdentifier("editor.text")
                .accessibilityLabel("Text úkolu")
            if text.isEmpty {
                Text("Napiš úkol nebo použij mikrofon")
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 14)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(minHeight: 120, maxHeight: 260)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Styl.linka, lineWidth: 1))
    }

    private var predmetCip: some View {
        Button {
            vyberPredmetu = true
        } label: {
            Cip(text: denik.predmet(predmetId)?.nazev ?? "Předmět", vybrany: predmetId != nil)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("editor.predmet")
        .accessibilityHint("Vybere předmět úkolu")
    }

    private var terminCip: some View {
        Menu {
            Button("Dnes") { nastavTermin(CasoveStitky.den(za: 0, od: Cas.ted())) }
            Button("Zítra") { nastavTermin(CasoveStitky.den(za: 1, od: Cas.ted())) }
            if let pristi = pristiHodina {
                Button("Příští hodina (\(CasoveStitky.terminKratce(pristi, ted: Cas.ted())))") {
                    nastavTermin(pristi)
                }
            }
            Button("Vybrat datum…") {
                zvoleneDatum = termin ?? CasoveStitky.den(za: 1, od: Cas.ted())
                vyberData = true
            }
            Button("Bez termínu") { nastavTermin(nil) }
        } label: {
            Cip(
                text: termin.map { "Na kdy: " + CasoveStitky.terminKratce($0, ted: Cas.ted()) } ?? "Na kdy",
                vybrany: termin != nil
            )
        }
        .accessibilityIdentifier("editor.nakdy")
    }

    private var mikrofon: some View {
        Button {
            prepniDiktovani()
        } label: {
            Image(systemName: diktovani.bezi ? "mic.fill" : "mic")
                .font(.title2)
                .frame(width: 52, height: 52)
                .foregroundStyle(diktovani.bezi ? Styl.pozadi : Color.primary)
                .background(Circle().fill(diktovani.bezi ? Color.primary : Color.clear))
                .overlay(Circle().stroke(diktovani.bezi ? Color.primary : Styl.linka, lineWidth: 1))
                .scaleEffect(diktovani.bezi && pulz ? 1.08 : 1)
                .animation(diktovani.bezi ? .easeInOut(duration: 0.8).repeatForever(autoreverses: true) : .default, value: pulz)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .onChange(of: diktovani.bezi) { _, bezi in pulz = bezi }
        .accessibilityLabel(diktovani.bezi ? "Ukončit diktování" : "Diktovat")
        .accessibilityHint(diktovani.bezi ? "" : "Nadiktovaný text se připojí k úkolu")
        .accessibilityIdentifier("editor.mikrofon")
    }

    private var aktualniJazyk: String {
        jazyk ?? vychoziJazyk
    }

    private func prepniDiktovani() {
        if diktovani.bezi {
            diktovani.zastav()
            return
        }
        let zaklad = text
        Task {
            await diktovani.spust(jazyk: aktualniJazyk, zaklad: zaklad) { novy in
                text = novy
            }
        }
    }

    private var prepinacJazyka: some View {
        Button {
            jazyk = jeCestina ? "en-US" : "cs-CZ"
        } label: {
            HStack(spacing: 4) {
                Text("CZ")
                    .fontWeight(jeCestina ? .bold : .regular)
                    .foregroundStyle(jeCestina ? Color.primary : Color.secondary)
                Text("|").foregroundStyle(.secondary)
                Text("EN")
                    .fontWeight(jeCestina ? .regular : .bold)
                    .foregroundStyle(jeCestina ? Color.secondary : Color.primary)
            }
            .font(.footnote)
            .padding(.horizontal, 10)
            .frame(minHeight: 44)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Styl.linka, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(diktovani.bezi)
        .accessibilityLabel(jeCestina ? "Jazyk diktování: čeština" : "Jazyk diktování: angličtina")
        .accessibilityHint("Klepnutím přepnete jazyk")
    }

    private var tlacitkoUlozit: some View {
        Button(action: ulozit) {
            Text("Uložit")
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: 52)
                .foregroundStyle(Styl.pozadi)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.primary))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(cistyText.isEmpty)
        .opacity(cistyText.isEmpty ? 0.4 : 1)
        .accessibilityIdentifier("editor.ulozit")
    }

    private var vyberDataList: some View {
        NavigationStack {
            VStack {
                DatePicker(
                    "Termín",
                    selection: $zvoleneDatum,
                    in: CasoveStitky.den(za: 0, od: Cas.ted())...,
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .environment(\.locale, Locale(identifier: "cs_CZ"))
                .padding()
                Spacer(minLength: 0)
            }
            .navigationTitle("Na kdy")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zrušit") { vyberData = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Hotovo") {
                        nastavTermin(CasoveStitky.kalendar.startOfDay(for: zvoleneDatum))
                        vyberData = false
                    }
                }
            }
        }
        .tint(.primary)
    }

    private func zavri() {
        diktovani.zastav()
        if let naZavreni {
            naZavreni()
        } else {
            dismiss()
        }
    }

    // MARK: - Koncept

    private struct KonceptKlic: Equatable {
        let text: String
        let predmetId: UUID?
        let termin: Date?
    }

    private var nabizenyKoncept: Koncept? {
        guard puvodni == nil, !konceptVyrizen, text.isEmpty,
              let koncept = denik.koncept,
              !koncept.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return koncept
    }

    private func nabidkaKonceptu(_ koncept: Koncept) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Rozepsaný úkol (\(koncept.zarizeni), \(CasoveStitky.datumCas(koncept.upraveno)))")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Text(koncept.text)
                .lineLimit(2)
            HStack(spacing: 10) {
                Button {
                    pokracujVKonceptu(koncept)
                } label: {
                    Text("Pokračovat v rozepsaném úkolu")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .foregroundStyle(Styl.pozadi)
                        .background(Capsule().fill(Color.primary))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("editor.pokracovat")
                Button("Zahodit") {
                    denik.smazKoncept()
                    konceptVyrizen = true
                }
                .frame(minHeight: 44)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.primary, lineWidth: 1))
        .accessibilityElement(children: .contain)
    }

    private func pokracujVKonceptu(_ koncept: Koncept) {
        text = koncept.text
        predmetId = koncept.predmetId
        termin = koncept.termin
        terminRucne = koncept.termin != nil
        vytvoreno = koncept.vytvoreno ?? Cas.ted().naSekundy
        konceptVyrizen = true
    }

    private func ulozKoncept() {
        guard puvodni == nil, !cistyText.isEmpty else { return }
        denik.ulozKoncept(Koncept(
            text: text,
            predmetId: predmetId,
            termin: termin,
            vytvoreno: vytvoreno,
            upraveno: Cas.ted().naSekundy,
            zarizeni: Denik.typZarizeni
        ))
    }

    private func zrusit() {
        if puvodni == nil && !cistyText.isEmpty {
            potvrditZruseni = true
        } else {
            zavri()
        }
    }

    // MARK: - Akce

    private var pristiHodina: Date? {
        guard let predmetId else { return nil }
        return denik.logika.pristiHodina(predmetu: predmetId, po: Cas.ted())
    }

    private func nastavTermin(_ novy: Date?) {
        termin = novy
        terminRucne = true
    }

    /// Po výběru předmětu se termín předvyplní na jeho příští hodinu (pokud ho uživatel nezadal sám).
    private func vyberPredmet(_ id: UUID?) {
        predmetId = id
        guard !terminRucne, let id else { return }
        termin = denik.logika.pristiHodina(predmetu: id, po: Cas.ted())
    }

    private func ulozit() {
        diktovani.zastav()
        let ted = Cas.ted().naSekundy
        if var ukol = puvodni {
            if ukol.text != cistyText {
                ukol.upravenText = ted
            }
            ukol.text = cistyText
            ukol.predmetId = predmetId
            ukol.termin = termin
            ukol.upraveno = ted
            denik.uloz(ukol)
        } else {
            denik.uloz(Ukol(
                text: cistyText,
                predmetId: predmetId,
                termin: termin,
                vytvoreno: vytvoreno ?? ted,
                upraveno: ted
            ))
            denik.smazKoncept()
        }
        zavri()
    }
}
