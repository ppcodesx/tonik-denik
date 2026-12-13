# Úkolníček

Jednoduchý školní deník úkolů pro iPhone a iPad. Úkol se napíše nebo nadiktuje (česky i anglicky), přiřadí se k předmětu a termínu podle rozvrhu. Úkoly a rozvrh se mohou synchronizovat mezi zařízeními přes sdílenou složku v iCloud Drive.

- Žádný účet, žádný server, žádná analytika. Data zůstávají v zařízení a ve složce, kterou si vyberete.
- Aplikace nepotřebuje placený vývojářský účet Apple. Instaluje se nástrojem Sideloadly.
- Minimální verze systému: iOS a iPadOS 17.

## Co aplikace umí

- **Seznam úkolů:** nesplněné nahoře, u každého předmět, kdy byl napsán a do kdy je.
- **Nový úkol:** text (psaním nebo diktováním), předmět a termín. Po výběru předmětu se termín sám nastaví na příští hodinu toho předmětu.
- **Návrh předmětu:** když právě probíhá hodina (nebo skončila před méně než 15 minutami), nabídne se nahoře její předmět.
- **Rozvrh:** mřížka Po až Pá. V editoru se u každé hodiny nastaví předmět a čas od do. Čas platí pro všechny dny, pokud nezapnete „Jiný čas jen v tento den“.
- **Import rozvrhu z CSV** (viz níže).
- **Synchronizace** přes složku v iCloud Drive, včetně rozepsaného úkolu.
- **iPad:** seznam vlevo, úkol, rozvrh nebo nastavení vpravo.

## Sestavení

Aplikaci sestavuje GitHub Actions (soubor `.github/workflows/build.yml`) při každém odeslání změn. Mac k tomu není potřeba.

1. Na GitHubu otevřete záložku **Actions** a poslední úspěšné sestavení „Build“.
2. Dole v části **Artifacts** stáhněte:
   - **ipa:** soubor `Ukolnicek.ipa` pro instalaci,
   - **screenshots:** snímky obrazovky z iPhonu (a z iPadu, pokud byl testován) pro kontrolu vzhledu.
3. Testy na iPadu běží jen tehdy, když zpráva změny obsahuje `[ipad]`, nebo při ručním spuštění (Actions > Build > Run workflow > zaškrtnout iPad).

Sestavení na vlastním Macu (Xcode 16 nebo novější):

```sh
brew install xcodegen
xcodegen generate
open Ukolnicek.xcodeproj
```

Minimální verzi systému změníte v `project.yml` (řádek `iOS: "17.0"`).

## Instalace do iPhonu nebo iPadu přes Sideloadly

Potřebujete počítač s Windows nebo macOS, kabel k zařízení a Apple ID (stačí bezplatné).

1. Na Windows nainstalujte **iTunes** a **iCloud** z odkazů na webu sideloadly.io (ne z Microsoft Store) a potom **Sideloadly**. Restartujte počítač.
2. Připojte iPhone kabelem a odemkněte ho. Na dotaz „Důvěřovat tomuto počítači?“ klepněte na **Důvěřovat**.
3. Spusťte Sideloadly a přetáhněte do něj `Ukolnicek.ipa`.
4. Vyberte zařízení, zadejte své Apple ID a klikněte na **Start**. Zadejte heslo a případně ověřovací kód.
5. Až Sideloadly ukáže **Done**, v iPhonu:
   - **Nastavení > Soukromí a zabezpečení > Režim pro vývojáře:** zapnout, restartovat a po restartu potvrdit **Zapnout**.
   - **Nastavení > Obecné > Správa VPN a zařízení:** klepnout na svůj e-mail a dát **Důvěřovat**.
6. Spusťte aplikaci **Úkolníček**.

Apple ID v Sideloadly slouží jen k podepsání aplikace. Nemusí být stejné jako Apple ID přihlášené v zařízení, takže můžete aplikaci podepsat svým Apple ID a nainstalovat ji do telefonu dítěte.

Pokud má zařízení zapnutý Čas u obrazovky s omezením instalace aplikací, instalace selže. Dočasně ji povolte: Nastavení > Čas u obrazovky > Omezení obsahu a soukromí > Nákupy v iTunes a App Store > Instalace aplikací > Povolit.

### Po 7 dnech je potřeba aplikaci nainstalovat znovu

S bezplatným Apple ID platí podpis aplikace jen **7 dní**. Potom se aplikace přestane otevírat. Stačí zařízení znovu připojit k počítači a v Sideloadly zopakovat **Start** se stejným souborem. **Úkoly ani rozvrh se tím neztratí.**

Bezplatné Apple ID dovolí mít takto nainstalované nejvýše 3 aplikace najednou.

## Sdílená složka a synchronizace

Při prvním spuštění se aplikace zeptá, kam ukládat úkoly. Složku můžete vybrat nebo změnit i později v **Nastavení > Úložiště a synchronizace**.

### Obě zařízení mají stejné Apple ID

1. V aplikaci **Soubory** vytvořte v iCloud Drive novou složku, například **Úkolníček**.
2. V Úkolníčku na prvním zařízení zvolte **Vybrat složku** a vyberte ji.
3. Na druhém zařízení vyberte tutéž složku.

Úkoly, rozvrh i rozepsaný úkol se pak doplňují samy: po otevření aplikace a každých 30 sekund, dokud je otevřená. Čas poslední synchronizace je vidět v Nastavení.

### Zařízení mají různá Apple ID (například telefon dítěte a iPad rodiče)

1. Na zařízení rodiče vytvořte v iCloud Drive složku **Úkolníček**.
2. V aplikaci Soubory na složku dlouze podržte, zvolte **Sdílet** > **Spolupracovat** (případně **Sdílet složku**) a pozvěte Apple ID dítěte. Oprávnění nastavte na **Mohou provádět změny**.
3. Na zařízení dítěte pozvánku přijměte. Složka se objeví v iCloud Drive.
4. V Úkolníčku vyberte tuto složku na obou zařízeních.

### Jak synchronizace funguje

- Každý úkol je ve složce jako samostatný soubor `ukol-<id>.json`, rozvrh v `rozvrh.json`, rozepsaný úkol v `koncept.json`.
- Když se stejný úkol změní na dvou zařízeních, platí novější změna.
- Smazaný úkol se 30 dní uchovává jako smazaný, aby se smazání dostalo na všechna zařízení. Potom se soubor odstraní.
- Když vybraná složka není dostupná, aplikace ukládá do zařízení a upozorní na to. Po obnovení přístupu se data přesunou do složky.

## Import rozvrhu z CSV

Rozvrh jde naklikat přímo v aplikaci. Pro rychlé vyplnění lze použít i soubor CSV v kódování UTF-8 se středníky (Nastavení > Importovat z CSV). Před importem se ukáže náhled a případné chyby s čísly řádků.

```csv
den;hodina;predmet
Po;1;Český jazyk
Po;2;Matematika
Út;1;Matematika
```

- **den:** Po, Út, St, Čt, Pá (diakritika a velikost písmen nevadí),
- **hodina:** číslo 1 až 12,
- **predmet:** název předmětu. Předmět, který ještě neexistuje, se přidá.

## Soukromí

Aplikace nic neodesílá ani nesbírá. Mikrofon a rozpoznávání řeči se používají jen při diktování. Pokud to zařízení umí, řeč se rozpoznává přímo v zařízení. Jinak ji systém iOS zpracuje u Applu jako při běžném diktování.

## Struktura projektu

- `App/`: zdrojové kódy (SwiftUI). `Model/` data, `Services/` logika (časové štítky, rozvrh, CSV, slučování, diktování), `Storage/` ukládání do souborů a sdílená složka, `Stav/` stav aplikace, `Views/` obrazovky.
- `Tests/`: testy logiky. `UITests/`: průchod obrazovkami se snímky.
- `ci/`: pomocné skripty pro GitHub Actions.
- `design/`: ikona a prototyp vzhledu.
