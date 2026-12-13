import Foundation

/// Import rozvrhu z CSV: UTF-8, oddělovač středník, hlavička `den;hodina;predmet`.
/// Příklad řádku: `Po;1;Český jazyk`.
enum RozvrhCSV {
    struct Radek: Equatable {
        let cisloRadku: Int
        let den: Den
        let hodina: Int
        let predmet: String
    }

    struct Chyba: Equatable, Identifiable {
        let cisloRadku: Int
        let popis: String
        var id: String { "\(cisloRadku)-\(popis)" }
    }

    struct Vysledek: Equatable {
        var radky: [Radek] = []
        var chyby: [Chyba] = []

        var jeBezChyb: Bool { chyby.isEmpty && !radky.isEmpty }
    }

    static let maxHodina = 12

    static func nacti(data: Data) -> Vysledek {
        guard let text = String(data: data, encoding: .utf8) else {
            return Vysledek(chyby: [Chyba(cisloRadku: 0, popis: "Soubor není v kódování UTF-8.")])
        }
        return nacti(text: text)
    }

    static func nacti(text: String) -> Vysledek {
        var vysledek = Vysledek()
        var obsazeno: [String: Int] = [:]
        var text = text
        if text.hasPrefix("\u{FEFF}") { text.removeFirst() }

        let radky = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")
        var hlavickaNalezena = false

        for (index, surovy) in radky.enumerated() {
            let cislo = index + 1
            let radek = surovy.trimmingCharacters(in: .whitespaces)
            if radek.isEmpty { continue }
            let sloupce = radek.components(separatedBy: ";").map { $0.trimmingCharacters(in: .whitespaces) }

            if !hlavickaNalezena {
                let hlavicka = sloupce.map {
                    $0.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
                }
                guard hlavicka == ["den", "hodina", "predmet"] else {
                    vysledek.chyby.append(Chyba(cisloRadku: cislo, popis: "První řádek musí být hlavička „den;hodina;predmet“."))
                    return vysledek
                }
                hlavickaNalezena = true
                continue
            }

            guard sloupce.count == 3 else {
                vysledek.chyby.append(Chyba(cisloRadku: cislo, popis: "Řádek musí mít 3 sloupce oddělené středníkem, má \(sloupce.count)."))
                continue
            }
            guard let den = Den(text: sloupce[0]) else {
                vysledek.chyby.append(Chyba(cisloRadku: cislo, popis: "Neznámý den „\(sloupce[0])“. Použijte Po, Út, St, Čt nebo Pá."))
                continue
            }
            guard let hodina = Int(sloupce[1]), (1...maxHodina).contains(hodina) else {
                vysledek.chyby.append(Chyba(cisloRadku: cislo, popis: "Hodina „\(sloupce[1])“ musí být číslo od 1 do \(maxHodina)."))
                continue
            }
            guard !sloupce[2].isEmpty else {
                vysledek.chyby.append(Chyba(cisloRadku: cislo, popis: "Chybí název předmětu."))
                continue
            }
            let klic = "\(den.rawValue)-\(hodina)"
            if let prvni = obsazeno[klic] {
                vysledek.chyby.append(Chyba(cisloRadku: cislo, popis: "\(den.zkratka) \(hodina). hodina už je zadaná na řádku \(prvni)."))
                continue
            }
            obsazeno[klic] = cislo
            vysledek.radky.append(Radek(cisloRadku: cislo, den: den, hodina: hodina, predmet: sloupce[2]))
        }

        if !hlavickaNalezena {
            vysledek.chyby.append(Chyba(cisloRadku: 0, popis: "Soubor je prázdný."))
        } else if vysledek.radky.isEmpty && vysledek.chyby.isEmpty {
            vysledek.chyby.append(Chyba(cisloRadku: 0, popis: "Soubor neobsahuje žádné hodiny."))
        }
        return vysledek
    }

    /// Názvy předmětů ze souboru, které v rozvrhu zatím nejsou.
    static func novePredmety(_ vysledek: Vysledek, v rozvrhu: Rozvrh) -> [String] {
        var videne = Set<String>()
        var nove: [String] = []
        for radek in vysledek.radky where rozvrhu.predmet(nazev: radek.predmet) == nil {
            if videne.insert(radek.predmet.lowercased()).inserted {
                nove.append(radek.predmet)
            }
        }
        return nove
    }

    /// Nahradí buňky rozvrhu obsahem souboru. Chybějící předměty přidá, hodiny doplní.
    static func pouzij(_ vysledek: Vysledek, na rozvrh: inout Rozvrh) {
        rozvrh.rozvrh = []
        for radek in vysledek.radky {
            let predmet = rozvrh.predmet(nazev: radek.predmet) ?? rozvrh.pridejPredmet(nazev: radek.predmet)
            rozvrh.zajistiHodiny(radek.hodina)
            rozvrh.nastav(predmet.id, den: radek.den, hodina: radek.hodina)
        }
    }
}
