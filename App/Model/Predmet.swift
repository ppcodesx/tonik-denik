import Foundation

struct Predmet: Codable, Identifiable, Hashable {
    var id: UUID
    var nazev: String
    var zkratka: String
}

extension Predmet {
    /// Výchozí předměty. Pevná ID, aby se shodovala na všech zařízeních.
    /// Od Milníku 2 je bude možné upravit v rozvrhu.
    static let vychozi: [Predmet] = [
        Predmet(id: UUID(uuidString: "A1A94B50-33DC-43AA-94E9-0BA4CBDE0046")!, nazev: "Český jazyk", zkratka: "ČJ"),
        Predmet(id: UUID(uuidString: "DCE9D061-744F-4534-9D75-2CA7490C438D")!, nazev: "Matematika", zkratka: "M"),
        Predmet(id: UUID(uuidString: "B71D01CD-F157-405F-BBF6-2B35F764A51A")!, nazev: "Angličtina", zkratka: "Aj"),
        Predmet(id: UUID(uuidString: "0F43A85F-DF8B-46AF-ADC6-3309361B9F7D")!, nazev: "Prvouka", zkratka: "Prv"),
        Predmet(id: UUID(uuidString: "AC3BBB5A-10E9-4749-ACFC-99B6951CB34B")!, nazev: "Tělocvik", zkratka: "Tv"),
        Predmet(id: UUID(uuidString: "B6631FFE-9A40-434E-A450-D0B3D83E3BDE")!, nazev: "Hudební výchova", zkratka: "Hv"),
        Predmet(id: UUID(uuidString: "0C726E36-96AD-4955-835B-D1673A2BF9BB")!, nazev: "Výtvarná výchova", zkratka: "Vv"),
    ]
}
