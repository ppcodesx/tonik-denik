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
        guard let hodina = rozvrh.hodiny.first(where: {
            $0.zacatek <= minuty && minuty < $0.zacatek + rozvrh.delkaHodiny
        }) else { return nil }
        return (den, hodina.cislo)
    }

    /// Návrh předmětu: probíhající hodina, jinak hodina skončená před méně než 15 minutami.
    func navrh(ted: Date) -> Navrh? {
        guard let den = den(ted) else { return nil }
        let minuty = minutyOdPulnoci(ted)

        // Právě probíhající hodina s předmětem.
        for hodina in rozvrh.hodiny where hodina.zacatek <= minuty && minuty < hodina.zacatek + rozvrh.delkaHodiny {
            if let predmet = rozvrh.predmet(rozvrh.predmetId(den: den, hodina: hodina.cislo)) {
                return Navrh(predmet: predmet, hodina: hodina.cislo, popis: "právě teď, \(hodina.cislo). hodina")
            }
        }
        // Naposledy skončená hodina (před méně než 15 minutami).
        let skoncene = rozvrh.hodiny
            .filter { h in
                let konec = h.zacatek + rozvrh.delkaHodiny
                return konec <= minuty && minuty < konec + Self.dobehMinut
            }
            .sorted { $0.zacatek > $1.zacatek }
        for hodina in skoncene {
            if let predmet = rozvrh.predmet(rozvrh.predmetId(den: den, hodina: hodina.cislo)) {
                return Navrh(predmet: predmet, hodina: hodina.cislo, popis: "před chvílí, \(hodina.cislo). hodina")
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
            let hodiny = rozvrh.rozvrh
                .filter { $0.den == den && $0.predmetId == predmetId }
                .compactMap { rozvrh.hodina($0.hodina) }
            let vyhovuje = hodiny.contains { posun > 0 || $0.zacatek > minuty }
            if vyhovuje { return datum }
        }
        return nil
    }

    /// Věta pod rozvrhem, např. „Dnes je neděle. Zítra začíná hodinou Český jazyk.“
    func vetaONejblizsiHodine(ted: Date) -> String {
        let minuty = minutyOdPulnoci(ted)
        if let den = den(ted) {
            for hodina in rozvrh.hodiny {
                guard let predmet = rozvrh.predmet(rozvrh.predmetId(den: den, hodina: hodina.cislo)) else { continue }
                if hodina.zacatek <= minuty && minuty < hodina.zacatek + rozvrh.delkaHodiny {
                    return "Právě probíhá \(hodina.cislo). hodina: \(predmet.nazev)."
                }
                if hodina.zacatek > minuty {
                    return "Další hodina je \(hodina.cislo). v \(hodina.zacatekText): \(predmet.nazev)."
                }
            }
        }
        let uvod = den(ted) == nil ? "Dnes je \(nazevDne(ted)). " : "Dnes už žádná hodina není. "
        let dnes = kalendar.startOfDay(for: ted)
        for posun in 1..<8 {
            guard let datum = kalendar.date(byAdding: .day, value: posun, to: dnes),
                  let den = den(datum) else { continue }
            let prvni = rozvrh.hodiny.lazy
                .compactMap { rozvrh.predmet(rozvrh.predmetId(den: den, hodina: $0.cislo)) }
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
