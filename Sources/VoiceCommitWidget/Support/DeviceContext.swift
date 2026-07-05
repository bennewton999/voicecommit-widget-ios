import Foundation

#if os(iOS)
import UIKit
#endif

/// Collects device / app metadata to attach to a submission.
///
/// This is the native counterpart to the web widget's `comprehensive_data`. It flows
/// into the feedback record's `metadata` and into the server-side AI analysis.
enum DeviceContext {

    /// A JSON-serializable snapshot of the current app + device environment.
    static func snapshot() -> [String: Any] {
        var data: [String: Any] = [:]

        let info = Bundle.main.infoDictionary
        data["app_version"] = info?["CFBundleShortVersionString"] as? String
        data["app_build"] = info?["CFBundleVersion"] as? String
        data["app_name"] = info?["CFBundleName"] as? String
        data["bundle_id"] = Bundle.main.bundleIdentifier

        data["locale"] = Locale.current.identifier
        data["timezone"] = TimeZone.current.identifier
        data["sdk"] = "voicecommit-widget-ios"
        data["sdk_version"] = VoiceCommitWidget.version
        data["device_model"] = modelIdentifier()

        #if os(iOS)
        data["platform"] = "ios"
        data["os"] = "iOS \(UIDevice.current.systemVersion)"
        data["os_version"] = UIDevice.current.systemVersion
        data["device_type"] = UIDevice.current.userInterfaceIdiom == .pad ? "tablet" : "mobile"
        #elseif os(macOS)
        data["platform"] = "macos"
        let os = ProcessInfo.processInfo.operatingSystemVersion
        data["os"] = "macOS \(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
        data["os_version"] = "\(os.majorVersion).\(os.minorVersion).\(os.patchVersion)"
        data["device_type"] = "desktop"
        #endif

        // Drop nil values so the payload stays clean.
        return data.compactMapValues { $0 }
    }

    /// A short user-agent string identifying the SDK + device.
    static func userAgent() -> String {
        let snap = snapshot()
        let os = snap["os"] as? String ?? "unknown"
        let model = snap["device_model"] as? String ?? "unknown"
        return "VoiceCommitWidget-iOS/\(VoiceCommitWidget.version) (\(model); \(os))"
    }

    /// Hardware model identifier, e.g. "iPhone16,2".
    private static func modelIdentifier() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = withUnsafeBytes(of: &systemInfo.machine) { raw -> String in
            guard let base = raw.baseAddress else { return "" }
            return String(cString: base.assumingMemoryBound(to: CChar.self))
        }
        return machine.isEmpty ? "unknown" : machine
    }
}
