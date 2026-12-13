import Foundation

/// České časové štítky: „Napsáno 13. 12. 2026, 16:55“, „do zítřka“ apod.
/// Formátuje se ručně, aby výsledek nezávisel na jazyku systému.
enum CasoveStitky {
    static var kalendar: Calendar {
        var k = Calendar(identifier: .gregorian)
        k.timeZone = .current
        k.locale = Locale(identifier: "cs_CZ")
        return k
    }

    /// „13. 12. 2026, 16:55“
    static func datumCas(_ datum: Date, kalendar k: Calendar = kalendar) -> String {
        let c = k.dateComponents([.day, .month, .year, .hour, .minute], from: datum)
        let minuta = String(format: "%02d", c.minute ?? 0)
        return "\(c.day ?? 0). \(c.month ?? 0). \(c.year ?? 0), \(c.hour ?? 0):\(minuta)"
    }

    /// „13. 12.“ (s rokem, pokud není letošní)
    static func datum(_ datum: Date, ted: Date, kalendar k: Calendar = kalendar) -> String {
        let c = k.dateComponents([.day, .month, .year], from: datum)
        let letos = k.component(.year, from: ted)
        if c.year == letos {
            return "\(c.day ?? 0). \(c.month ?? 0)."
        }
        return "\(c.day ?? 0). \(c.month ?? 0). \(c.year ?? 0)"
    }

    /// Počet dní od dneška do zadaného dne (záporný = v minulosti).
    static func rozdilDni(_ datum: Date, ted: Date, kalendar k: Calendar = kalendar) -> Int {
        let od = k.startOfDay(for: ted)
        let do_ = k.startOfDay(for: datum)
        return k.dateComponents([.day], from: od, to: do_).day ?? 0
    }

    private static let dnyKdy = ["neděle", "pondělí", "úterý", "středa", "čtvrtek", "pátek", "sobota"]
    private static let dnyDoKdy = ["neděle", "pondělí", "úterý", "středy", "čtvrtka", "pátku", "soboty"]

    /// Termín v kartě úkolu: „na dnes“, „do zítřka“, „do pátku“, „do 20. 12.“
    static func termin(_ termin: Date, ted: Date, kalendar k: Calendar = kalendar) -> String {
        let dny = rozdilDni(termin, ted: ted, kalendar: k)
        switch dny {
        case 0: return "na dnes"
        case 1: return "do zítřka"
        case 2: return "do pozítří"
        case 3...6: return "do " + dnyDoKdy[k.component(.weekday, from: termin) - 1]
        default: return "do " + datum(termin, ted: ted, kalendar: k)
        }
    }

    /// Termín na čipu „Na kdy“: „dnes“, „zítra“, „pátek“, „20. 12.“
    static func terminKratce(_ termin: Date, ted: Date, kalendar k: Calendar = kalendar) -> String {
        let dny = rozdilDni(termin, ted: ted, kalendar: k)
        switch dny {
        case 0: return "dnes"
        case 1: return "zítra"
        case 2: return "pozítří"
        case 3...6: return dnyKdy[k.component(.weekday, from: termin) - 1]
        default: return datum(termin, ted: ted, kalendar: k)
        }
    }

    /// Šedý řádek pod úkolem: „Napsáno … · Upraveno … · do zítřka“
    static func meta(_ ukol: Ukol, ted: Date, kalendar k: Calendar = kalendar) -> String {
        var casti = ["Napsáno " + datumCas(ukol.vytvoreno, kalendar: k)]
        if let upraveno = ukol.upravenText {
            casti.append("Upraveno " + datumCas(upraveno, kalendar: k))
        }
        if let t = ukol.termin {
            casti.append(termin(t, ted: ted, kalendar: k))
        }
        return casti.joined(separator: " · ")
    }

    /// Začátek dne o `dny` dní později než `ted`.
    static func den(za dny: Int, od ted: Date, kalendar k: Calendar = kalendar) -> Date {
        let dnes = k.startOfDay(for: ted)
        return k.date(byAdding: .day, value: dny, to: dnes) ?? dnes
    }
}
