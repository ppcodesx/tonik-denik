import AVFoundation
import Foundation
import Observation
import Speech

/// Diktování textu úkolu: `SFSpeechRecognizer` + `AVAudioEngine`, čeština nebo angličtina.
/// Průběžný přepis se připojuje k textu, který už v poli byl.
@MainActor
@Observable
final class Diktovani {
    enum Problem: Equatable {
        case mikrofonZakazan
        case rozpoznavaniZakazano
        case nedostupne
        case chyba(String)

        var zprava: String {
            switch self {
            case .mikrofonZakazan:
                return "Úkolníček nemá přístup k mikrofonu. Povolte ho v Nastavení iPhonu: Soukromí a zabezpečení > Mikrofon > Úkolníček."
            case .rozpoznavaniZakazano:
                return "Úkolníček nemá povolené rozpoznávání řeči. Povolte ho v Nastavení iPhonu: Soukromí a zabezpečení > Rozpoznávání řeči > Úkolníček."
            case .nedostupne:
                return "Rozpoznávání řeči pro zvolený jazyk teď není dostupné. Zkontrolujte připojení k internetu, nebo zkuste druhý jazyk."
            case .chyba(let text):
                return "Diktování se nepodařilo spustit. \(text)"
            }
        }

        /// Problém vyřeší uživatel v Nastavení systému.
        var vedeDoNastaveni: Bool {
            self == .mikrofonZakazan || self == .rozpoznavaniZakazano
        }
    }

    private(set) var bezi = false
    var problem: Problem?

    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var pozadavek: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var uloha: SFSpeechRecognitionTask?
    @ObservationIgnored private var rozpoznavac: SFSpeechRecognizer?

    /// Spojí původní text s přepisem: mezi ně dá mezeru, pokud tam žádná není.
    nonisolated static func spoj(zaklad: String, prepis: String) -> String {
        guard !prepis.isEmpty else { return zaklad }
        guard !zaklad.isEmpty else { return prepis }
        if let posledni = zaklad.last, posledni.isWhitespace || posledni.isNewline {
            return zaklad + prepis
        }
        return zaklad + " " + prepis
    }

    /// Spustí diktování. `aktualizace` dostává celý text pole (původní text + průběžný přepis).
    func spust(jazyk: String, zaklad: String, aktualizace: @escaping (String) -> Void) async {
        guard !bezi else { return }
        problem = nil

        guard await Self.povoleniRozpoznavani() else {
            problem = .rozpoznavaniZakazano
            return
        }
        guard await AVAudioApplication.requestRecordPermission() else {
            problem = .mikrofonZakazan
            return
        }
        guard let rozpoznavac = SFSpeechRecognizer(locale: Locale(identifier: jazyk)), rozpoznavac.isAvailable else {
            problem = .nedostupne
            return
        }
        self.rozpoznavac = rozpoznavac

        do {
            let relace = AVAudioSession.sharedInstance()
            try relace.setCategory(.record, mode: .measurement, options: .duckOthers)
            try relace.setActive(true, options: .notifyOthersOnDeactivation)

            let pozadavek = SFSpeechAudioBufferRecognitionRequest()
            pozadavek.shouldReportPartialResults = true
            pozadavek.addsPunctuation = true
            if rozpoznavac.supportsOnDeviceRecognition {
                // Pokud to zařízení umí, zvuk neopustí telefon.
                pozadavek.requiresOnDeviceRecognition = true
            }
            self.pozadavek = pozadavek

            let vstup = engine.inputNode
            let format = vstup.outputFormat(forBus: 0)
            vstup.removeTap(onBus: 0)
            vstup.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                pozadavek.append(buffer)
            }
            engine.prepare()
            try engine.start()
            bezi = true

            uloha = rozpoznavac.recognitionTask(with: pozadavek) { [weak self] vysledek, chyba in
                let prepis = vysledek?.bestTranscription.formattedString
                let konec = chyba != nil || (vysledek?.isFinal ?? false)
                Task { @MainActor in
                    guard let self else { return }
                    if let prepis {
                        aktualizace(Diktovani.spoj(zaklad: zaklad, prepis: prepis))
                    }
                    if konec {
                        self.zastav()
                    }
                }
            }
        } catch {
            zastav()
            problem = .chyba(error.localizedDescription)
        }
    }

    /// Ukončí diktování (opětovné klepnutí, uložení, odchod do pozadí).
    func zastav() {
        if engine.isRunning {
            engine.stop()
        }
        engine.inputNode.removeTap(onBus: 0)
        pozadavek?.endAudio()
        pozadavek = nil
        uloha?.finish()
        uloha = nil
        if bezi {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
        bezi = false
    }

    private static func povoleniRozpoznavani() async -> Bool {
        switch SFSpeechRecognizer.authorizationStatus() {
        case .authorized: return true
        case .denied, .restricted: return false
        case .notDetermined:
            return await withCheckedContinuation { pokracovani in
                SFSpeechRecognizer.requestAuthorization { stav in
                    pokracovani.resume(returning: stav == .authorized)
                }
            }
        @unknown default: return false
        }
    }
}
