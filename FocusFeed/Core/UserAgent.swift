import UIKit

/// User-Agent eines aktuellen Mobile Safari.
///
/// Instagram und YouTube liefern dann dieselbe mobile Web-Version wie im echten Safari aus,
/// statt einer eingeschränkten „WebView“-Variante.
enum UserAgent {
    @MainActor
    static var mobileSafari: String {
        let version = UIDevice.current.systemVersion            // z. B. "26.1" oder "17.5.1"
        let parts = version.split(separator: ".").map(String.init)
        let major = parts.first ?? "17"
        let minor = parts.count > 1 ? parts[1] : "0"

        // Ab iOS 26 friert Safari die OS-Version im User-Agent auf 18_6 ein.
        let osToken: String
        if let majorNumber = Int(major), majorNumber >= 26 {
            osToken = "18_6"
        } else {
            osToken = parts.prefix(3).joined(separator: "_")
        }
        let device = UIDevice.current.userInterfaceIdiom == .pad ? "iPad; CPU OS" : "iPhone; CPU iPhone OS"

        return "Mozilla/5.0 (\(device) \(osToken) like Mac OS X) AppleWebKit/605.1.15 "
            + "(KHTML, like Gecko) Version/\(major).\(minor) Mobile/15E148 Safari/604.1"
    }
}
