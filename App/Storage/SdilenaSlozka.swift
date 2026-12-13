import Foundation

/// Uživatelem vybraná složka (typicky v iCloud Drive). Přístup se uchovává jako záložka
/// (bookmark) v UserDefaults a při každém spuštění se obnoví. Nevyžaduje žádné entitlements.
enum SdilenaSlozka {
    private static let klicZalozky = "slozka.zalozka"
    private static let klicNazvu = "slozka.nazev"

    enum Chyba: LocalizedError {
        case bezPristupu
        case nelzeObnovit

        var errorDescription: String? {
            switch self {
            case .bezPristupu: return "Ke složce se nepodařilo získat přístup."
            case .nelzeObnovit: return "Vybranou složku se nepodařilo najít. Vyberte ji prosím znovu v Nastavení."
            }
        }
    }

    /// Název vybrané složky pro zobrazení, nebo `nil`, pokud žádná vybraná není.
    static var nazev: String? {
        UserDefaults.standard.string(forKey: klicNazvu)
    }

    static var jeVybrana: Bool {
        UserDefaults.standard.data(forKey: klicZalozky) != nil
    }

    /// Uloží záložku na složku vrácenou výběrem složky. Přístup ke složce nechá otevřený.
    static func uloz(_ url: URL) throws -> URL {
        let pristup = url.startAccessingSecurityScopedResource()
        do {
            let data = try url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil)
            UserDefaults.standard.set(data, forKey: klicZalozky)
            UserDefaults.standard.set(url.lastPathComponent, forKey: klicNazvu)
            return url
        } catch {
            if pristup { url.stopAccessingSecurityScopedResource() }
            throw error
        }
    }

    /// Obnoví přístup k uložené složce. Vrací `nil`, pokud žádná vybraná není.
    /// Zastaralou záložku obnoví. Přístup zůstane otevřený po celou dobu běhu aplikace.
    static func obnov() throws -> URL? {
        guard let data = UserDefaults.standard.data(forKey: klicZalozky) else { return nil }
        var zastarala = false
        let url: URL
        do {
            url = try URL(resolvingBookmarkData: data, options: [], relativeTo: nil, bookmarkDataIsStale: &zastarala)
        } catch {
            throw Chyba.nelzeObnovit
        }
        guard url.startAccessingSecurityScopedResource() else {
            throw Chyba.bezPristupu
        }
        if zastarala, let nova = try? url.bookmarkData(options: [], includingResourceValuesForKeys: nil, relativeTo: nil) {
            UserDefaults.standard.set(nova, forKey: klicZalozky)
        }
        UserDefaults.standard.set(url.lastPathComponent, forKey: klicNazvu)
        return url
    }

    /// Zapomene vybranou složku (data v ní zůstanou).
    static func zapomen() {
        UserDefaults.standard.removeObject(forKey: klicZalozky)
        UserDefaults.standard.removeObject(forKey: klicNazvu)
    }
}
