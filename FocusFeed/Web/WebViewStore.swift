import SwiftUI
import WebKit

/// Hält pro Plattform genau eine WebView, damit Seite, Scrollposition und Login beim
/// Tab-Wechsel erhalten bleiben.
@MainActor
final class WebViewStore: ObservableObject {
    private var controllers: [PlatformID: PlatformWebController] = [:]
    private var settings: FilterSettings
    private let appState: AppState
    private let debug: DebugStore

    init(settings: FilterSettings, appState: AppState, debug: DebugStore) {
        self.settings = settings
        self.appState = appState
        self.debug = debug
    }

    func controller(for platform: PlatformID) -> PlatformWebController {
        if let existing = controllers[platform] { return existing }
        let controller = PlatformWebController(
            module: Platforms.module(for: platform),
            settings: settings,
            appState: appState,
            debug: debug
        )
        controllers[platform] = controller
        return controller
    }

    /// Neue Einstellungen an alle WebViews weitergeben (live, ohne Reload).
    func apply(settings newSettings: FilterSettings) {
        settings = newSettings
        for controller in controllers.values {
            controller.apply(settings: newSettings)
        }
    }

    func pauseMedia(for platform: PlatformID) {
        controllers[platform]?.pauseMedia()
    }

    func reloadAll() {
        controllers.values.forEach { $0.reload() }
    }
}

/// SwiftUI-Hülle um die (langlebige) WKWebView eines Controllers.
struct PlatformWebView: UIViewRepresentable {
    let controller: PlatformWebController

    func makeUIView(context: Context) -> WKWebView {
        controller.webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}
