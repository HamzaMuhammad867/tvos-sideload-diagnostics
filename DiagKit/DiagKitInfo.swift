import Foundation

/// A deliberately tiny dynamic framework, standing in for a large embedded framework such as VLCKit.
public enum DiagKitInfo {
    public static func greeting() -> String {
        let bundle = Bundle(for: Marker.self)
        let version = bundle.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        return "loaded (DiagKit.framework \(version))"
    }

    private final class Marker {}
}
