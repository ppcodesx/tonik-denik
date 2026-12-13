import Foundation

/// Výpočty nad rozvrhem: návrh předmětu, příští hodina předmětu, věta o nejbližší hodině.
struct RozvrhLogika {
    let rozvrh: Rozvrh
    var kalendar: Calendar = CasoveStitky.kalendar

    /// Jak dlouho po konci hodiny se ještě navrhuje její předmět.
    static let dobehMinut = 15

    struct Navrh: Equatable {
        let predmet: Predmet
        let hodina: Int
        /// „právě teď, 3. hodina“ nebo „před chvílí, 2. hodina“
        let popis: String
    }

    private func minutyOdPulnoci(_ datum: Date) -> Int {
        let c = kalendar.dateComponents([.hour, .minute], from: datum)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    private func den(_ datum: Date) -> Den? {
        Den(weekday: kalendar.component(.weekday, from: datum))
    }

    /// Právě probíhající hodina (bez ohledu na předmět), pro zvýraznění v mřížce.
    func probihajici(ted: Date) -> (den: Den, hodina: Int)? {
        guard let den = den(ted) else { return nil }
        let minuty = minutyOdPulnoci(ted)
        guard let lekce = rozvrh.lekce(den: den).first(where: { $0.zacatek <= minuty && minuty < $0.konec })
        else { return nil }
        return (den, lekce.cislo)
    }

    /// Návrh předmětu: probíhající hodina, jinak hodina skončená před méně než 15 minutami.
    func navrh(ted: Date) -> Navrh? {
        guard let den = den(ted) else { return nil }
        let minuty = minutyOdPulnoci(ted)
        let lekce = rozvrh.lekce(den: den)

        for l in lekce where l.zacatek <= minuty && minuty < l.konec {
            if let predmet = rozvrh.predmet(l.predmetId) {
                return Navrh(predmet: predmet, hodina: l.cislo, popis: "právě teď, \(l.cislo). hodina")
            }
        }
        let skoncene = lekce
            .filter { $0.konec <= minuty && minuty < $0.konec + Self.dobehMinut }
            .sorted { $0.konec > $1.konec }
        for l in skoncene {
            if let predmet = rozvrh.predmet(l.predmetId) {
                return Navrh(predmet: predmet, hodina: l.cislo, popis: "před chvílí, \(l.cislo). hodina")
            }
        }
        return nil
    }

    /// Začátek dne s nejbližší následující hodinou předmětu (hodina, která ještě nezačala).
    func pristiHodina(predmetu predmetId: UUID, po ted: Date) -> Date? {
        let dnes = kalendar.startOfDay(for: ted)
        let minuty = minutyOdPulnoci(ted)
        for posun in 0..<15 {
            guard let datum = kalendar.date(byAdding: .day, value: posun, to: dnes),
                  let den = den(datum) else { continue }
            let vyhovuje = rozvrh.lekce(den: den).contains {
                $0.predmetId == predmetId && (posun > 0 || $0.zacatek > minuty)
            }
            if vyhovuje { return datum }
        }
        return nil
    }

    /// Věta pod rozvrhem, např. „Dnes je neděle. Zítra začíná hodinou Český jazyk.“
    func vetaONejblizsiHodine(ted: Date) -> String {
        let minuty = minutyOdPulnoci(ted)
        if let den = den(ted) {
            for l in rozvrh.lekce(den: den) {
                guard let predmet = rozvrh.predmet(l.predmetId) else { continue }
                if l.zacatek <= minuty && minuty < l.konec {
                    return "Právě probíhá \(l.cislo). hodina: \(predmet.nazev)."
                }
                if l.zacatek > minuty {
                    return "Další hodina je \(l.cislo). v \(CasText.zobraz(l.zacatek)): \(predmet.nazev)."
                }
            }
        }
        let uvod = den(ted) == nil ? "Dnes je \(nazevDne(ted)). " : "Dnes už žádná hodina není. "
        let dnes = kalendar.startOfDay(for: ted)
        for posun in 1..<8 {
            guard let datum = kalendar.date(byAdding: .day, value: posun, to: dnes),
                  let den = den(datum) else { continue }
            let prvni = rozvrh.lekce(den: den).lazy
                .compactMap { rozvrh.predmet($0.predmetId) }
                .first
            if let prvni {
                let kdy = posun == 1 ? "Zítra" : Self.vDen(den)
                return uvod + "\(kdy) začíná hodinou \(prvni.nazev)."
            }
        }
        return rozvrh.rozvrh.isEmpty ? "Rozvrh je zatím prázdný. Vyplníte ho tlačítkem Upravit." : uvod
    }

    private func nazevDne(_ datum: Date) -> String {
        let nazvy = ["neděle", "pondělí", "úterý", "středa", "čtvrtek", "pátek", "sobota"]
        return nazvy[kalendar.component(.weekday, from: datum) - 1]
    }

    /// „V pondělí“, „Ve středu“ …
    static func vDen(_ den: Den) -> String {
        switch den {
        case .po: return "V pondělí"
        case .ut: return "V úterý"
        case .st: return "Ve středu"
        case .ct: return "Ve čtvrtek"
        case .pa: return "V pátek"
        }
    }
}
