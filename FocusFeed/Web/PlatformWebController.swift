import SwiftUI
import UIKit
import WebKit
import ObjectiveC

/// Besitzt die WKWebView einer Plattform und implementiert Navigation, Blockierung,
/// JS↔Swift-Kommunikation, Pull-to-Refresh und JS-Dialoge.
@MainActor
final class PlatformWebController: NSObject, ObservableObject {
    let module: PlatformModule
    let webView: WKWebView

    @Published private(set) var isLoading = false
    @Published private(set) var canGoBack = false
    /// Hintergrundfarbe der Seite (für Statusleiste/Home-Indikator-Bereich).
    @Published private(set) var pageColor: UIColor = .systemBackground
    /// true, sobald die erste Seite sichtbar ist (bis dahin nativer Ladebildschirm).
    @Published private(set) var hasContent = false

    private var settings: FilterSettings
    private let appState: AppState
    private let debug: DebugStore
    private let refreshControl = UIRefreshControl()
    private var hasLoaded = false
    /// Schutz gegen Endlosschleifen, falls die Startseite selbst blockiert würde.
    private var forcedLoads: [Date] = []
    private var observations: [NSKeyValueObservation] = []

    init(module: PlatformModule, settings: FilterSettings, appState: AppState, debug: DebugStore) {
        self.module = module
        self.settings = settings
        self.appState = appState
        self.debug = debug

        let configuration = WKWebViewConfiguration()
        // Login bleibt erhalten: gemeinsamer, persistenter Datenspeicher.
        configuration.websiteDataStore = .default()
        // Kein Autoplay: Medien starten nur nach Tippen.
        configuration.mediaTypesRequiringUserActionForPlayback = .all
        configuration.allowsInlineMediaPlayback = true
        configuration.allowsPictureInPictureMediaPlayback = true
        configuration.defaultWebpagePreferences.preferredContentMode = .mobile
        configuration.userContentController = WKUserContentController()

        webView = WKWebView(frame: .zero, configuration: configuration)
        super.init()

        configuration.userContentController.add(WeakScriptMessageHandler(self), name: WebScripts.messageHandlerName)
        WebScripts.install(into: configuration.userContentController, module: module, settings: settings)

        webView.customUserAgent = UserAgent.mobileSafari
        webView.allowsBackForwardNavigationGestures = true   // Zurück-Swipe
        webView.allowsLinkPreview = false
        webView.isInspectable = true                         // Safari Web Inspector
        webView.navigationDelegate = self
        webView.uiDelegate = self

        // App-Gefühl: kein weißes Aufblitzen, keine Scrollbalken, kein Zoomen,
        // keine „‹ › Fertig“-Leiste über der Tastatur.
        webView.isOpaque = false
        webView.backgroundColor = .systemBackground
        webView.scrollView.backgroundColor = .systemBackground
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.showsHorizontalScrollIndicator = false
        webView.scrollView.bouncesZoom = false
        webView.scrollView.keyboardDismissMode = .interactive
        webView.hideInputAccessoryView()

        refreshControl.addTarget(self, action: #selector(pullToRefresh), for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl

        observations.append(webView.observe(\.isLoading, options: [.new]) { [weak self] webView, _ in
            let loading = webView.isLoading
            Task { @MainActor in self?.isLoading = loading }
        })
        observations.append(webView.observe(\.themeColor, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.updatePageColor() }
        })
        observations.append(webView.observe(\.underPageBackgroundColor, options: [.new]) { [weak self] _, _ in
            Task { @MainActor in self?.updatePageColor() }
        })
        observations.append(webView.observe(\.canGoBack, options: [.new]) { [weak self] webView, _ in
            let canGoBack = webView.canGoBack
            Task { @MainActor in self?.canGoBack = canGoBack }
        })
    }

    private func updatePageColor() {
        let color = webView.themeColor ?? webView.underPageBackgroundColor ?? .systemBackground
        if color != pageColor { pageColor = color }
    }

    private func revealContent() {
        guard !hasContent else { return }
        hasContent = true
    }

    // MARK: - Laden

    /// Beim ersten Anzeigen des Tabs: Sprach-Cookies setzen und Startseite laden.
    func loadIfNeeded() {
        guard !hasLoaded else { return }
        hasLoaded = true
        // In Unit-Tests nichts aus dem Netz laden.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
        Task {
            await installDefaultCookies()
            loadStartPage()
        }
        // Spätestens nach 8 s die WebView zeigen, auch wenn das Laden hängt.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(8))
            self?.revealContent()
        }
    }

    func loadStartPage() {
        load(module.startURL(settings: settings))
    }

    /// Öffnet einen Pfad (z. B. aus einem focusfeed://-Link), sofern er nicht blockiert ist.
    func open(path: String) {
        guard let url = module.url(forPath: path) else { return }
        hasLoaded = true
        if let decision = URLBlocker.evaluate(url, module: module, settings: settings) {
            handle(decision)
        } else {
            load(url)
        }
    }

    func goBack() {
        if webView.canGoBack { webView.goBack() }
    }

    func reload() {
        if webView.url == nil { loadStartPage() } else { webView.reload() }
    }

    func pauseMedia() {
        webView.evaluateJavaScript(
            "window.__focusfeed && window.__focusfeed.pauseAllMedia(); document.querySelectorAll('video,audio').forEach(function(m){m.pause()}); void 0;",
            completionHandler: nil
        )
    }

    private func load(_ url: URL) {
        var request = URLRequest(url: url)
        // Englisch erzwingen, damit textbasierte Selektoren stabil sind.
        request.setValue("en-US,en;q=0.9", forHTTPHeaderField: "Accept-Language")
        webView.load(request)
    }

    private func installDefaultCookies() async {
        let cookies = module.defaultCookies()
        guard !cookies.isEmpty else { return }
        let store = webView.configuration.websiteDataStore.httpCookieStore
        let existing = await store.allCookies()
        for cookie in cookies {
            let alreadySet = existing.contains { $0.name == cookie.name && hostMatches($0.domain.trimmingCharacters(in: CharacterSet(charactersIn: ".")), suffixes: [cookie.domain.trimmingCharacters(in: CharacterSet(charactersIn: "."))]) }
            if !alreadySet { await store.setCookie(cookie) }
        }
    }

    @objc private func pullToRefresh() {
        reload()
        // Spätestens nach 10 s ausblenden, falls didFinish nie kommt.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(10))
            self?.refreshControl.endRefreshing()
        }
    }

    // MARK: - Einstellungen live übernehmen

    func apply(settings newSettings: FilterSettings) {
        let oldSettings = settings
        guard newSettings != oldSettings else { return }
        settings = newSettings

        // 1. Für künftige Seitenaufrufe: User Scripts mit neuer Config.
        WebScripts.install(into: webView.configuration.userContentController, module: module, settings: newSettings)
        // 2. Für die aktuelle Seite: live per evaluateJavaScript, ohne Reload.
        webView.evaluateJavaScript(WebScripts.updateConfigCall(module: module, settings: newSettings), completionHandler: nil)

        guard hasLoaded, webView.url != nil else { return }
        // 3. Neuer Modus → neue Startseite (z. B. „Nur Nachrichten“ → DMs).
        if module.startPath(settings: oldSettings) != module.startPath(settings: newSettings),
           module.id == .instagram, oldSettings.instagram.mode != newSettings.instagram.mode {
            loadStartPage()
            return
        }
        // 4. Aktuelle Seite inzwischen blockiert? → weg da.
        if let url = webView.url, let decision = URLBlocker.evaluate(url, module: module, settings: newSettings) {
            handle(decision)
        }
    }

    // MARK: - Blockieren

    /// Reaktion auf eine blockierte URL: Meldung + Umleitung bzw. zurück zur Startseite.
    func handle(_ decision: BlockDecision) {
        appState.showToast("Blockiert: \(decision.label)")
        debug.recordBlock(platform: module.id, label: decision.label)
        if decision.staysOnPage {
            pauseMedia()
            return
        }

        // Endlosschleifen-Schutz: max. 4 erzwungene Ladevorgänge in 10 Sekunden.
        let now = Date()
        forcedLoads = forcedLoads.filter { now.timeIntervalSince($0) < 10 } + [now]
        guard forcedLoads.count <= 4 else {
            debug.log(platform: module.id, "Zu viele Umleitungen – Abbruch (\(decision.ruleID))")
            return
        }

        if let redirect = decision.redirectPath, let url = module.url(forPath: redirect),
           URLBlocker.evaluate(url, module: module, settings: settings) == nil {
            load(url)
        } else {
            loadStartPage()
        }
    }

    // MARK: - Nachrichten aus JS

    fileprivate func handleScriptMessage(_ body: Any) {
        guard let dict = body as? [String: Any], let type = dict["type"] as? String else { return }
        switch type {
        case "blocked":
            let decision = BlockDecision(
                ruleID: dict["ruleId"] as? String ?? "?",
                label: dict["label"] as? String ?? "Inhalt",
                redirectPath: dict["redirect"] as? String,
                staysOnPage: dict["stay"] as? Bool ?? false
            )
            handle(decision)
        case "stats":
            let rules = (dict["rules"] as? [[String: Any]] ?? []).map { rule in
                DebugStore.RuleCount(
                    id: rule["id"] as? String ?? "?",
                    label: rule["label"] as? String ?? "?",
                    enabled: rule["enabled"] as? Bool ?? false,
                    count: (rule["count"] as? NSNumber)?.intValue ?? 0
                )
            }
            debug.update(platform: module.id, rules: rules, url: dict["url"] as? String)
        case "ready":
            // Seite zeigt sichtbaren Inhalt → Ladebildschirm ausblenden.
            updatePageColor()
            revealContent()
        case "log":
            debug.log(platform: module.id, dict["message"] as? String ?? "")
        default:
            break
        }
    }

    // MARK: - Hilfen

    private func openExternally(_ url: URL) {
        UIApplication.shared.open(url)
    }

    private var presentingViewController: UIViewController? {
        var controller = webView.window?.rootViewController
        while let presented = controller?.presentedViewController { controller = presented }
        return controller
    }
}

// MARK: - WKNavigationDelegate

extension PlatformWebController: WKNavigationDelegate {
    /// Private WebKit-Policy „erlauben, aber keinen Universal Link in eine native App öffnen“.
    /// Verhindert, dass instagram.com-/youtube.com-Links die echte App starten.
    private static let allowWithoutAppLink = WKNavigationActionPolicy(rawValue: WKNavigationActionPolicy.allow.rawValue + 2) ?? .allow

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = navigationAction.request.url else { return .allow }
        let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true

        switch NavigationPolicy.classify(url, module: module) {
        case .webInternal:
            return .allow

        case .systemLink:
            openExternally(url)
            return .cancel

        case .appRedirect:
            // instagram://, youtube://, App Store … → nicht in native Apps springen.
            debug.log(platform: module.id, "App-Weiterleitung unterdrückt: \(url.absoluteString)")
            return .cancel

        case .external:
            guard isMainFrame else { return .allow }   // eingebettete Inhalte (iframes) erlauben
            openExternally(url)                        // externe Links → Safari
            return .cancel

        case .auxiliary:
            return isMainFrame ? Self.allowWithoutAppLink : .allow

        case .platform:
            guard isMainFrame else { return .allow }
            if let decision = URLBlocker.evaluate(url, module: module, settings: settings) {
                // Erst abbrechen, dann (im nächsten Runloop-Durchlauf) umleiten.
                Task { @MainActor [weak self] in self?.handle(decision) }
                return .cancel
            }
            return Self.allowWithoutAppLink
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        refreshControl.endRefreshing()
        updatePageColor()
        // Normalerweise meldet das Seiten-Skript „ready“; das hier ist nur die Absicherung.
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(2))
            self?.revealContent()
        }
    }



    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        refreshControl.endRefreshing()
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        refreshControl.endRefreshing()
        let nsError = error as NSError
        // -999 = abgebrochen (z. B. durch unsere eigene Blockierung) → kein Fehler.
        if nsError.code != NSURLErrorCancelled && nsError.code != 102 {
            debug.log(platform: module.id, "Ladefehler: \(error.localizedDescription)")
        }
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

// MARK: - WKUIDelegate

extension PlatformWebController: WKUIDelegate {
    /// Links mit target="_blank": Plattform-Links im selben WebView, alles andere in Safari.
    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        guard let url = navigationAction.request.url else { return nil }
        switch NavigationPolicy.classify(url, module: module) {
        case .platform, .auxiliary:
            if let decision = URLBlocker.evaluate(url, module: module, settings: settings) {
                handle(decision)
            } else {
                load(url)
            }
        case .external, .systemLink:
            openExternally(url)
        case .webInternal, .appRedirect:
            break
        }
        return nil
    }

    /// Kamera/Mikrofon (z. B. Videoaufnahme): iOS fragt den Nutzer.
    func webView(
        _ webView: WKWebView,
        decideMediaCapturePermissionsFor origin: WKSecurityOrigin,
        initiatedBy frame: WKFrameInfo,
        type: WKMediaCaptureType
    ) async -> WKPermissionDecision {
        .prompt
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in continuation.resume() })
            guard let presenter = presentingViewController else { continuation.resume(); return }
            presenter.present(alert, animated: true)
        }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String, initiatedByFrame frame: WKFrameInfo) async -> Bool {
        await withCheckedContinuation { (continuation: CheckedContinuation<Bool, Never>) in
            let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "Abbrechen", style: .cancel) { _ in continuation.resume(returning: false) })
            alert.addAction(UIAlertAction(title: "OK", style: .default) { _ in continuation.resume(returning: true) })
            guard let presenter = presentingViewController else { continuation.resume(returning: false); return }
            presenter.present(alert, animated: true)
        }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo
    ) async -> String? {
        await withCheckedContinuation { (continuation: CheckedContinuation<String?, Never>) in
            let alert = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
            alert.addTextField { $0.text = defaultText }
            alert.addAction(UIAlertAction(title: "Abbrechen", style: .cancel) { _ in continuation.resume(returning: nil) })
            alert.addAction(UIAlertAction(title: "OK", style: .default) { [weak alert] _ in
                continuation.resume(returning: alert?.textFields?.first?.text)
            })
            guard let presenter = presentingViewController else { continuation.resume(returning: nil); return }
            presenter.present(alert, animated: true)
        }
    }
}

// MARK: - Tastatur ohne Formular-Leiste

extension WKWebView {
    /// Entfernt die „‹ › Fertig“-Leiste, die WebKit über der Tastatur einblendet: Die interne
    /// Content-View bekommt eine Unterklasse, deren inputAccessoryView nil liefert.
    func hideInputAccessoryView() {
        guard let contentView = scrollView.subviews.first(where: {
            String(describing: type(of: $0)).hasPrefix("WKContent")
        }), let baseClass = object_getClass(contentView) else { return }

        let subclassName = "\(NSStringFromClass(baseClass))_FocusFeedNoAccessory"
        var subclass: AnyClass? = NSClassFromString(subclassName)
        if subclass == nil, let newClass = objc_allocateClassPair(baseClass, subclassName, 0) {
            let block: @convention(block) (AnyObject) -> AnyObject? = { _ in nil }
            let selector = #selector(getter: UIResponder.inputAccessoryView)
            class_addMethod(newClass, selector, imp_implementationWithBlock(block), "@@:")
            objc_registerClassPair(newClass)
            subclass = newClass
        }
        if let subclass { object_setClass(contentView, subclass) }
    }
}

// MARK: - WKScriptMessageHandler (über schwache Referenz, sonst Retain-Cycle)

@MainActor
private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: PlatformWebController?

    init(_ target: PlatformWebController) {
        self.target = target
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.handleScriptMessage(message.body)
    }
}
