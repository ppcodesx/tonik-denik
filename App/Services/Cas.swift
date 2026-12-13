import Foundation

/// Zdroj aktuálního času. UI testy ho posouvají argumentem `-uitest-cas <ISO 8601>`,
/// aby návrhy podle rozvrhu vycházely pokaždé stejně.
enum Cas {
    static var posun: TimeInterval = {
        let argumenty = ProcessInfo.processInfo.arguments
        guard let i = argumenty.firstIndex(of: "-uitest-cas"), i + 1 < argumenty.count,
              let cil = ISO8601DateFormatter().date(from: argumenty[i + 1]) else { return 0 }
        return cil.timeIntervalSinceNow
    }()

    static func ted() -> Date {
        Date().addingTimeInterval(posun)
    }
}
