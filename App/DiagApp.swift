import SwiftUI
#if HAS_KIT
import DiagKit
#endif

@main
struct DiagApp: App {
    var body: some Scene {
        WindowGroup { DiagView() }
    }
}

struct DiagView: View {
    private let groupID = "group.com.optesol.sldiag"

    private var variant: String {
        #if VARIANT_BASE
        return "Base (A or D)"
        #elseif VARIANT_FRAMEWORK
        return "B – embedded framework"
        #elseif VARIANT_TOPSHELF
        return "C – Top Shelf extension"
        #else
        return "Full (E or F) – framework + Top Shelf"
        #endif
    }

    private var frameworkStatus: String {
        #if HAS_KIT
        return DiagKitInfo.greeting()
        #else
        return "not embedded in this variant"
        #endif
    }

    private var plugIns: String {
        guard let url = Bundle.main.builtInPlugInsURL,
              let items = try? FileManager.default.contentsOfDirectory(atPath: url.path),
              !items.isEmpty else { return "none" }
        return items.joined(separator: ", ")
    }

    /// App Group fallback: if the container isn't available (unsigned / free account), report it
    /// instead of crashing; the app keeps working with its own sandbox.
    private var appGroupStatus: String {
        if let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID) {
            return "available (\(url.lastPathComponent))"
        }
        return "not available – using app sandbox instead"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            Text("Sideload diagnostic").font(.largeTitle.bold())
            row("Variant", variant)
            row("Bundle ID", Bundle.main.bundleIdentifier ?? "?")
            row("Version", "\(Bundle.main.infoDictionary?["CFBundleShortVersionString"] ?? "?")")
            row("tvOS", UIDevice.current.systemVersion)
            row("Embedded framework", frameworkStatus)
            row("App extensions", plugIns)
            row("App Group \(groupID)", appGroupStatus)
            Text("If you can read this screen, this variant installed and launched successfully.")
                .foregroundStyle(.green)
                .padding(.top, 20)
        }
        .padding(80)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title).foregroundStyle(.secondary).frame(width: 520, alignment: .leading)
            Text(value)
        }
        .font(.title3)
    }
}
