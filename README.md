# FocusFeed

Instagram und YouTube **ohne Doomscrolling-Fallen**. FocusFeed ist eine iOS-App (Swift, SwiftUI,
iOS 17+), die die mobilen Web-Versionen von Instagram und YouTube in eigenen WebViews anzeigt und
alles herausfiltert, was zum endlosen Scrollen verleitet. Die Basics funktionieren weiter:
DMs, Profile, eigene Posts, Kommentare, Account-Suche, Abos.

- Keine Third-Party-Abhängigkeiten (außer XcodeGen zum Erzeugen des Projekts)
- Keine Capabilities, die einen bezahlten Developer-Account brauchen, und damit installierbar per
  **SideStore mit kostenloser Apple-ID**
- Alle Daten bleiben lokal: Einstellungen und Statistik liegen in UserDefaults, es gibt keine Netzwerkanfragen außer an
  Instagram/YouTube selbst

---

## Inhalt

1. [Funktionen](#funktionen)
2. [Voraussetzungen](#voraussetzungen)
3. [Bauen und testen](#bauen-und-testen)
4. [.ipa erzeugen](#ipa-erzeugen)
5. [Installation über SideStore](#installation-über-sidestore)
6. [7-Tage-Refresh](#7-tage-refresh)
7. [Kurzbefehle-Automation: Instagram → FocusFeed](#kurzbefehle-automation-instagram--focusfeed)
8. [Selektoren aktualisieren, wenn ein Filter nicht mehr greift](#selektoren-aktualisieren-wenn-ein-filter-nicht-mehr-greift)
9. [Architektur](#architektur)
10. [Neue Plattform hinzufügen](#neue-plattform-hinzufügen)
11. [Bekannte Grenzen](#bekannte-grenzen)

---

## Funktionen

### Instagram (jede Option einzeln schaltbar)

| Option | Default | Was passiert |
|---|---|---|
| Reels | an | Reels-Tab weg, `/reels/`-Seiten blockiert, Videos/Reels im Home-Feed ausgeblendet. Einzelne Reels, die dir jemand per DM schickt (`/reel/…`), lassen sich weiter öffnen. |
| Explore | an | Das Explore-Grid ist weg, die **Account-Suche bleibt**. Hashtag- und Orts-Grids (`/explore/tags/`, `/explore/locations/`) sind blockiert. |
| Vorschläge | an | „Suggested for you“-Accounts und vorgeschlagene Beiträge (auch Beiträge mit „Follow“-Button im Feed) sind ausgeblendet. |
| Werbung | an | Beiträge mit „Sponsored“ bzw. Werbe-Buttons („Shop now“, „Learn more“ …) sind ausgeblendet. |
| Stories | **aus** | Wenn an: Story-Leiste weg, `/stories/` blockiert. |
| Feed-Limit | an (20) | Nach X Beiträgen erscheint „Du bist durch ✓“ und es geht nicht weiter. |
| Modus | Normal | **Normal** (gefiltert) · **Nur Gefolgte** (chronologischer Following-Feed) · **Nur Nachrichten** (startet in den DMs, Feed/Reels/Explore komplett weg) |

### YouTube

| Option | Default | Was passiert |
|---|---|---|
| Shorts | an | Shorts-Regale, Shorts-Tab und `/shorts/`-URLs blockiert |
| Startseiten-Empfehlungen | an | Startseite leitet auf **Abos** um, die Suche ist über die Lupe erreichbar. Trends/Explore blockiert. |
| „Als Nächstes“ & Endscreen | an | Related-Videos unter dem Video und Vorschläge im Player sind weg |
| Autoplay | an | Autoplay-Schalter wird ausgeschaltet; springt YouTube nach Videoende trotzdem ohne dein Tippen zum nächsten Video, wird das blockiert |
| Kommentare | **aus** | Wenn an: Kommentare ausgeblendet |

### Allgemein

- **Vollbild wie eine native App**: keine eigenen Leisten, nur Instagram bzw. YouTube mit deren
  Navigation. Ein kleiner schwebender Knopf am Rand zeigt die restlichen Minuten (mit Ring) und lässt
  sich an den linken oder rechten Rand ziehen. Antippen öffnet ein Menü: Zeit heute, Plattform
  wechseln, Startseite, Neu laden, Statistik, Einstellungen.
- **Kein Website-Gefühl**: kein Zoomen, kein grauer Tipp-Blitz, kein Text-Markieren und kein
  Long-Press-Menü (außer in Eingabefeldern), keine Scrollbalken, keine „‹ › Fertig“-Leiste über der
  Tastatur, nativer Ladebildschirm statt weißer Fläche (`focusfeed-native.js`).
- **Tageslimit pro Plattform** (Default 30 Min.) mit Session-Timer im Menü.
  Ist das Limit erreicht, erscheint ein Sperrbildschirm bis Mitternacht. Die Zeit läuft nur, solange
  die Plattform sichtbar und die App im Vordergrund ist.
- **Statistik** (über das Menü): heute, letzte 7 Tage als Diagramm, Durchschnitt. Nur lokal, 90 Tage.
- **Hard Mode**: Wer Einstellungen **lockern** will (Filter aus, Limit hoch, Modus lockerer,
  Hard Mode aus …), muss 60 Sekunden warten und dann einen Satz abtippen. Einfügen funktioniert
  nicht, und wer die App verlässt, startet die Wartezeit neu. **Verschärfen geht immer sofort.**
- **Debug**: Treffer pro Regel, Schalter „Hervorheben statt Ausblenden“ (rote Umrandung), Log,
  Safari Web Inspector ist aktiviert.
- **Kein Autoplay** von Medien, keine „Open app“-Banner, keine Weiterleitungen in die nativen Apps.
  Externe Links öffnen in Safari.
- **Uploads** (Foto-Picker, Kamera, Videos) funktionieren über die normalen Upload-Dialoge.
- **URL-Scheme** `focusfeed://`:
  - `focusfeed://instagram`, `focusfeed://youtube`: Plattform öffnen
  - `focusfeed://instagram/direct/inbox/`: Plattform öffnen und Pfad laden (wenn erlaubt)
  - `focusfeed://settings`, `focusfeed://stats`

Einstellungen werden **live** in die WebViews übertragen, ohne Neuladen.

---

## Voraussetzungen

**Zum Bauen auf dem Mac:**

- macOS mit **Xcode 16** oder neuer (inkl. iOS-Simulator)
- **XcodeGen**: `brew install xcodegen`

**Ohne Mac:** GitHub Actions baut die .ipa automatisch bei jedem Push, siehe [.ipa erzeugen](#ipa-erzeugen).

**Zum Installieren:**

- iPhone mit iOS 17 oder neuer
- [SideStore](https://sidestore.io) mit deiner (kostenlosen) Apple-ID

---

## Bauen und testen

```bash
# Xcode-Projekt aus project.yml erzeugen (das .xcodeproj ist nicht eingecheckt)
xcodegen generate

# In Xcode öffnen und im Simulator starten
open FocusFeed.xcodeproj

# Oder: Build + Unit-Tests im Simulator per Kommandozeile
./scripts/test.sh
```

Die Unit-Tests prüfen unter anderem die URL-Blocklogik (`URLBlocker`), den Hard Mode, die
Persistenz der Einstellungen, die Nutzungsstatistik und dass jede Regel-ID aus Swift auch in der
jeweiligen Selektor-Datei vorkommt.

> Wenn du die App direkt aus Xcode auf dein iPhone spielen willst, wähle unter
> *Signing & Capabilities* dein „Personal Team“ (kostenlose Apple-ID). Das gilt dann ebenfalls 7 Tage.

---

## .ipa erzeugen

### Auf dem Mac

```bash
./scripts/build-ipa.sh
# → build/FocusFeed.ipa
```

Das Script erzeugt das Projekt, baut ein Release-Archiv mit `CODE_SIGNING_ALLOWED=NO` und packt
`Payload/FocusFeed.app` als **unsignierte** `.ipa`. SideStore signiert sie beim Installieren selbst.

### Ohne Mac (GitHub Actions)

Bei jedem Push baut der Workflow `.github/workflows/build.yml` auf einem macOS-Runner, führt die
Tests aus und lädt die .ipa hoch:

1. Auf GitHub ins Repository → **Actions** → Workflow **Build**
2. Neuesten erfolgreichen Lauf öffnen (oder über **Run workflow** manuell starten)
3. Unten bei **Artifacts** → **FocusFeed-ipa** herunterladen (ZIP, darin `FocusFeed.ipa`)
4. Die ZIP-Datei in der Dateien-App entpacken → `FocusFeed.ipa`

---

## Installation über SideStore

1. **SideStore einrichten**, falls noch nicht geschehen: Folge der offiziellen Anleitung auf
   [docs.sidestore.io](https://docs.sidestore.io). Du brauchst dafür einmalig einen Computer
   (für die Pairing-Datei) und danach auf dem iPhone die VPN-App, die SideStore zum Signieren nutzt.
2. `FocusFeed.ipa` aufs iPhone bringen (AirDrop, iCloud Drive, Dateien-App …).
3. SideStore öffnen → Tab **My Apps** → **+** oben links → `FocusFeed.ipa` auswählen.
4. Mit deiner Apple-ID signieren lassen und warten, bis FocusFeed installiert ist.
5. Beim ersten Start von FocusFeed in Instagram und YouTube einloggen. Der Login bleibt gespeichert.

Hinweise zur kostenlosen Apple-ID:

- Maximal **3 selbst signierte Apps** gleichzeitig aktiv (SideStore selbst zählt mit).
- Maximal **10 App-IDs pro 7 Tage**: Nicht ständig neu installieren, lieber aktualisieren.
- Eine neue Version installierst du genauso: neue `.ipa` über **+** wählen. Einstellungen und
  Logins bleiben erhalten, solange die Bundle-ID (`com.atrapfare.focusfeed`) gleich bleibt.

---

## 7-Tage-Refresh

Mit kostenloser Apple-ID sind signierte Apps **7 Tage** gültig. Danach startet FocusFeed nicht mehr,
bis du die Signatur erneuerst. Deine Daten bleiben dabei erhalten.

- **Manuell:** SideStore öffnen (VPN-App aktiv) → **My Apps** → **Refresh All**.
  Am besten alle paar Tage, nicht erst am letzten Tag.
- **Automatisch:** SideStore kann im Hintergrund erneuern (Einstellungen in SideStore → Background
  Refresh). Zuverlässiger ist eine Kurzbefehle-Automation, z. B. täglich um 20 Uhr:
  Kurzbefehle → **Automation** → **+** → **Tageszeit** → **Sofort ausführen** → Aktion
  „Refresh All“ von SideStore (wird nach der ersten Benutzung von SideStore in der Aktionsliste
  angeboten).

---

## Kurzbefehle-Automation: Instagram → FocusFeed

Damit das Öffnen der echten Instagram-App automatisch FocusFeed startet:

1. App **Kurzbefehle** → Tab **Automation** → **+** (bzw. **Neue Automation**)
2. **App** wählen
3. Bei **App** → **Instagram** auswählen, **Wird geöffnet** anhaken
4. **Sofort ausführen** wählen (und „Bei Ausführung benachrichtigen“ ausschalten)
5. **Weiter** → **Neue leere Automation** → Aktion **URLs öffnen** hinzufügen
6. Als URL eintragen: `focusfeed://instagram`
7. **Fertig**

Dasselbe für YouTube mit `focusfeed://youtube`. Weitere nützliche Ziele:

- `focusfeed://instagram/direct/inbox/`: direkt in die DMs
- `focusfeed://stats`: direkt zur Statistik

Tipp: Am konsequentesten ist es, die nativen Apps ganz zu löschen. Dann gibt es den Umweg gar
nicht. Mit der Automation kannst du sie aber behalten (z. B. für Funktionen, die im Web fehlen)
und landest trotzdem immer erst in FocusFeed.

---

## Selektoren aktualisieren, wenn ein Filter nicht mehr greift

Instagram und YouTube ändern regelmäßig ihr HTML. Dann taucht z. B. plötzlich wieder ein Reel im
Feed auf. Die Filter stehen deshalb in eigenen, kommentierten Dateien, getrennt von der Logik:

| Datei | Inhalt |
|---|---|
| `FocusFeed/WebScripts/instagram.selectors.js` | Was auf Instagram ausgeblendet wird |
| `FocusFeed/WebScripts/youtube.selectors.js` | Was auf YouTube ausgeblendet wird |
| `FocusFeed/WebScripts/focusfeed-core.js` | Die Engine (normalerweise nicht anfassen) |
| `FocusFeed/Platforms/*/…Module.swift` | URL-Regeln (welche Seiten blockiert/umgeleitet werden) |

### 1. Kaputte Regel finden

1. FocusFeed → **Einstellungen** → **Debug**
2. Unter Instagram/YouTube siehst du pro Regel, wie viele Elemente gerade gefiltert werden.
   Steht eine Regel auf **0** (orange), obwohl der Inhalt auf der Seite sichtbar ist, greift ihr
   Selektor nicht mehr.
3. **Hervorheben statt Ausblenden** einschalten: Gefilterte Elemente werden rot umrandet statt
   versteckt. So siehst du sofort, was erkannt wird und was nicht. (Im Hard Mode ist das eine
   Lockerung, also mit Wartezeit.)

### 2. Element untersuchen (Safari Web Inspector)

1. iPhone: **Einstellungen → Apps → Safari → Erweitert → Web-Inspektor** einschalten
2. iPhone per Kabel mit dem Mac verbinden
3. Mac: Safari → Einstellungen → Erweitert → „Funktionen für Webentwickler anzeigen“
4. Mac-Safari → Menü **Entwickler** → dein iPhone → **FocusFeed** → die Seite (instagram.com / m.youtube.com)
5. Mit dem Auswahlwerkzeug das Element antippen, das ausgeblendet werden soll

Achte auf **stabile Merkmale**, nicht auf zufällige Klassennamen wie `x1lliihq`:

- Link-Ziele: `a[href^="/reels/"]`, `a[href*="/reel/"]`
- `aria-label`, `role`, sichtbarer Text („Sponsored“, „Suggested for you“)
- Bei YouTube die Tag-Namen: `ytm-reel-shelf-renderer`, `ytm-comments-entry-point-header-renderer` …

In der Konsole des Inspectors kannst du Selektoren direkt testen:

```js
document.querySelectorAll('article:has(a[href*="/reel/"])').length
window.__focusfeed.getConfig()      // aktuelle Einstellungen der Engine
```

### 3. Selektor anpassen

Jede Regel in der Selektor-Datei hat zwei Arten von Treffern:

```js
{
  id: 'ads',                 // Regel-ID (passt zum Schalter in den Einstellungen)
  label: 'Werbung',
  css: [                     // reine CSS-Selektoren: sofort ausgeblendet, kein Flackern
    'article:has(a[href*="/ads/about"])'
  ],
  js: [                      // für Text/aria-label/„Container darum herum“
    {
      match: 'article span',            // Kandidaten
      text: /^(Sponsored|Gesponsert)$/i, // Text muss passen
      closest: 'article'                // stattdessen diesen Vorfahren ausblenden
    }
  ]
}
```

Weitere Optionen (`aria`, `paths`, `notInside`, `up`, `fallbackSelf`, `action: 'click'`) sind oben
in `instagram.selectors.js` erklärt. Pfad-abhängige CSS-Regeln gehen über das Attribut, das die
Engine setzt: `html[data-ff-path="/"] article { … }` wirkt nur im Home-Feed,
`html[data-ff-path^="/watch"] …` nur auf YouTube-Videoseiten.

**Sicherheitsnetz:** Ein JS-Treffer, der `main` oder mehr als einen Beitrag (`article`) enthält,
wird nicht ausgeblendet (steht dann im Debug-Log). So kann ein kaputter Selektor nicht den ganzen
Feed verschwinden lassen.

### 4. URL-Regeln

Welche **Seiten** blockiert oder umgeleitet werden, steht als regulärer Ausdruck in
`InstagramModule.swift` bzw. `YouTubeModule.swift` (`urlRules`). Dieselben Muster prüft Swift
bei echten Seitenaufrufen und die JS-Engine bei SPA-Navigationen. Nach einer Änderung:
Tests in `FocusFeedTests/URLBlockerTests.swift` ergänzen und `./scripts/test.sh` laufen lassen.

### 5. Neu bauen und installieren

Selektor-Dateien werden ins App-Bundle kopiert. Nach einer Änderung also neu bauen
(`./scripts/build-ipa.sh` oder Push → GitHub Actions) und in SideStore aktualisieren.

---

## Architektur

```
project.yml                     XcodeGen-Projekt (einzige Quelle, .xcodeproj wird erzeugt)
scripts/
  build-ipa.sh                  unsignierte Release-.ipa bauen
  test.sh                       Build + Unit-Tests im Simulator
  xcode-annotate.sh             Fehler als GitHub-Annotationen ausgeben
.github/workflows/build.yml     CI: Tests + .ipa als Artifact
FocusFeed/
  App/                          App-Einstieg, Vollbild-Layout + Sheets, globaler Zustand, Deep Links
  Core/
    PlatformModule.swift        Protokoll für Plattformen + URL-Regeln + Registry
    URLBlocker.swift            reine, testbare Blocklogik + Navigations-Klassifizierung + Deep Links
    FilterSettings.swift        Einstellungsmodell (JSON in UserDefaults, tolerant beim Laden)
    SettingsStore.swift         Persistenz + Hard-Mode-Gate
    HardModePolicy.swift        Was gilt als Lockern?
    UserAgent.swift             Mobile-Safari-User-Agent
  Platforms/
    Instagram/InstagramModule.swift
    YouTube/YouTubeModule.swift
  Web/
    PlatformWebController.swift WKWebView + Navigation-/UI-Delegate + Script-Message-Handler
    WebScripts.swift            Config für JS, WKUserScripts (documentStart/documentEnd)
    WebViewStore.swift          eine langlebige WebView pro Plattform
    PlatformScreen.swift        Vollbild-WebView, Timer-Knopf, Menü, Sperrbildschirm
  WebScripts/
    focusfeed-core.js           Filter-Engine
    focusfeed-native.js         natives App-Gefühl (Zoom, Tipp-Blitz, Markieren, Ladezustand)
    instagram.selectors.js      Instagram-Selektoren
    youtube.selectors.js        YouTube-Selektoren
  Usage/                        Nutzungszeit, Statistik
  Settings/                     Einstellungen, Hard-Mode-Gate, Debug
  Resources/Assets.xcassets     App-Icon
FocusFeedTests/                 Unit-Tests
```

**So greifen die Filter:**

1. **documentStart**: Swift injiziert `window.__ffConfig` (Einstellungen als JSON), die
   Selektor-Datei und die Engine. Die Engine legt sofort ein `<style>` mit allen CSS-Regeln an,
   sodass nichts aufblitzt, und hängt sich in `history.pushState/replaceState`, `popstate` und die
   Navigation API.
2. **documentEnd**: Die Engine wendet die JS-Regeln an und startet einen gedrosselten
   `MutationObserver` für nachgeladene Inhalte (alle 300 ms höchstens ein Durchlauf).
3. **Navigation** wird auf zwei Ebenen blockiert:
   - echte Seitenaufrufe: `WKNavigationDelegate.decidePolicyFor` → `URLBlocker`
   - SPA-Navigationen (laufen nicht durch den Delegate): JS-Hooks prüfen dieselben Muster
   Bei einem Treffer gibt es die Meldung „Blockiert: Reels“ und es geht zurück zur Startseite bzw.
   zur Umleitung (z. B. YouTube-Startseite → Abos).
4. **JS → Swift**: `WKScriptMessageHandler` „focusfeed“ (Blockierungen, Debug-Zähler, Logs).
   **Swift → JS**: `evaluateJavaScript("window.__focusfeed.updateConfig(…)")` bei jeder
   Einstellungsänderung, ohne Reload.
5. **Sprache**: Englisch wird erzwungen (`hl=en`, `Accept-Language`, YouTube-`PREF`-Cookie), damit
   textbasierte Selektoren stabil bleiben. Die Selektoren kennen zusätzlich die deutschen Texte.

---

## Neue Plattform hinzufügen

Beispiel Reddit:

1. `PlatformID` in `Core/PlatformModule.swift` um `case reddit` erweitern
2. `Platforms/Reddit/RedditModule.swift` anlegen (Protokoll `PlatformModule` implementieren:
   Hosts, Startseite, URL-Regeln, `ruleStates`)
3. `WebScripts/reddit.selectors.js` anlegen (Aufbau wie bei Instagram)
4. Modul in `Platforms.all` eintragen
5. Einstellungen in `FilterSettings.swift` ergänzen (eigenes `RedditSettings`-Struct), in
   `HardModePolicy.looseningChanges` die Lockerungen eintragen und eine Einstellungs-View anlegen
6. Tests ergänzen. `SelectorFilesTests` prüft automatisch, dass alle Regel-IDs in der
   Selektor-Datei stehen.

Menü, Timer, Statistik, Tageslimit und Debug-Bereich übernehmen neue Plattformen automatisch.

---

## Bekannte Grenzen

- FocusFeed filtert die **Web-Versionen**. Funktionen, die Instagram/YouTube im Web nicht anbieten,
  fehlen auch hier.
- Die Selektoren basieren auf dem aktuellen DOM. Nach größeren Updates von Instagram/YouTube kann
  ein Filter ausfallen, siehe [Selektoren aktualisieren](#selektoren-aktualisieren-wenn-ein-filter-nicht-mehr-greift).
- Das Feed-Limit gilt pro Seitenaufruf: Nach Neuladen zählt es neu (das Tageslimit bleibt).
- Reels im Home-Feed werden komplett ausgeblendet, auch Videos von Accounts, denen du folgst
  (Instagram unterscheidet Videos und Reels im Web nicht mehr).
- Der Autoplay-Wächter bei YouTube blockiert die automatische Weiterleitung. Lädt der Player das
  nächste Video trotzdem schon vor, wird es pausiert.
- Ohne Screen-Time-APIs (brauchen einen bezahlten Account) kann FocusFeed die nativen Apps nicht
  sperren. Dafür ist die [Kurzbefehle-Automation](#kurzbefehle-automation-instagram--focusfeed) da.
