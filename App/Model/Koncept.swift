import Foundation

/// Rozepsaný nový úkol. Ukládá se průběžně do `koncept.json` ve sdílené složce,
/// aby šlo v psaní pokračovat na jiném zařízení.
struct Koncept: Codable, Equatable {
    static let aktualniVerzeSchematu = 1

    var verzeSchematu: Int = Koncept.aktualniVerzeSchematu
    var text: String
    var predmetId: UUID?
    var termin: Date?
    var vytvoreno: Date?
    var upraveno: Date
    /// Typ zařízení, na kterém se psalo („iPhone“, „iPad“).
    var zarizeni: String
}
