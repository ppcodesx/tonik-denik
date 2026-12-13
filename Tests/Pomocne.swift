import Foundation

/// Kalendář pevně v pražském čase, aby testy nezávisely na nastavení simulátoru.
var prazskyKalendar: Calendar {
    var k = Calendar(identifier: .gregorian)
    k.timeZone = TimeZone(identifier: "Europe/Prague")!
    k.locale = Locale(identifier: "cs_CZ")
    return k
}

func datum(_ rok: Int, _ mesic: Int, _ den: Int, _ hodina: Int = 0, _ minuta: Int = 0) -> Date {
    prazskyKalendar.date(from: DateComponents(year: rok, month: mesic, day: den, hour: hodina, minute: minuta))!
}
