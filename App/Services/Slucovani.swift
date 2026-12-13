import Foundation

/// Sloučení dvou pohledů na úkoly (v paměti a na disku). Vyhrává novější `upraveno`.
/// Smazání se šíří příznakem `smazano`, který je obyčejnou změnou s vlastním `upraveno`.
enum Slucovani {
    struct Vysledek: Equatable {
        /// Sloučený seznam úkolů.
        var ukoly: [Ukol]
        /// Úkoly, které jsou v paměti novější než na disku a je potřeba je zapsat.
        var kZapisu: [Ukol]
    }

    static func sluc(pamet: [Ukol], disk: [Ukol]) -> Vysledek {
        var podleId: [UUID: Ukol] = [:]
        var kZapisu: [Ukol] = []
        for ukol in disk {
            if let jiny = podleId[ukol.id], jiny.upraveno >= ukol.upraveno { continue }
            podleId[ukol.id] = ukol
        }
        for ukol in pamet {
            if let naDisku = podleId[ukol.id] {
                if ukol.upraveno > naDisku.upraveno {
                    podleId[ukol.id] = ukol
                    kZapisu.append(ukol)
                }
            } else {
                // Na disku chybí: buď se ještě nestáhl z iCloudu, nebo ho jiné zařízení po 30 dnech
                // od smazání uklidilo. Necháme ho v paměti, ale nezapisujeme, ať nepřepíšeme novější verzi.
                if ukol.smazano == nil {
                    podleId[ukol.id] = ukol
                }
            }
        }
        return Vysledek(
            ukoly: podleId.values.sorted { $0.id.uuidString < $1.id.uuidString },
            kZapisu: kZapisu.sorted { $0.id.uuidString < $1.id.uuidString }
        )
    }

    /// Rozvrh se slučuje celý: platí novější.
    static func sluc(pamet: Rozvrh, disk: Rozvrh?) -> (rozvrh: Rozvrh, zapsat: Bool) {
        guard let disk else { return (pamet, false) }
        if pamet.upraveno > disk.upraveno { return (pamet, true) }
        return (disk, false)
    }
}
