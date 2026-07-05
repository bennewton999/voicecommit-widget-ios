import Foundation

/// Visual theme for the feedback sheet.
public enum VoiceCommitTheme: String, Sendable {
    case light
    case dark
    /// Follow the host app's / system appearance.
    case system
}

/// Immutable configuration for a VoiceCommit widget instance.
///
/// This is the native equivalent of the web widget's `init({ widgetId })` call.
public struct VoiceCommitConfig: Sendable {
    /// The widget's unique id, from the VoiceCommit dashboard.
    public let widgetId: String

    /// A domain registered in the widget's *allowed domains*. Native apps have no
    /// real origin, so this string is what authenticates the request. It is sent
    /// both in the request body and as an `Origin: https://<domain>` header so that
    /// both the `/submit` and `/config` endpoints authorize the call.
    public let domain: String

    /// Base API URL. Defaults to production.
    public let apiURL: URL

    /// Preferred appearance for the sheet.
    public let theme: VoiceCommitTheme

    public init(
        widgetId: String,
        domain: String,
        apiURL: URL = VoiceCommitConfig.defaultAPIURL,
        theme: VoiceCommitTheme = .system
    ) {
        self.widgetId = widgetId
        self.domain = domain
        self.apiURL = apiURL
        self.theme = theme
    }

    public static let defaultAPIURL = URL(string: "https://app.voicecommit.com/api")!
}

/// Entry point for the VoiceCommit iOS SDK.
///
/// Configure once at launch, then present ``VoiceCommitFeedbackView`` anywhere:
///
/// ```swift
/// // At app launch:
/// VoiceCommitWidget.configure(widgetId: "abc123", domain: "spotter.app")
///
/// // Anywhere in the UI:
/// .voiceCommitFeedbackSheet(isPresented: $showFeedback,
///                           context: ["screen": "workout", "userId": user.id])
/// ```
public enum VoiceCommitWidget {

    /// The active configuration, or `nil` until ``configure(widgetId:domain:apiURL:theme:)`` is called.
    public private(set) static var configuration: VoiceCommitConfig?

    /// SDK version, surfaced in submitted context and the user-agent.
    public static let version = "1.0.0"

    /// Configure the SDK. Call once, typically at app launch.
    public static func configure(
        widgetId: String,
        domain: String,
        apiURL: URL = VoiceCommitConfig.defaultAPIURL,
        theme: VoiceCommitTheme = .system
    ) {
        configuration = VoiceCommitConfig(
            widgetId: widgetId,
            domain: domain,
            apiURL: apiURL,
            theme: theme
        )
    }

    /// Configure the SDK with a pre-built config value.
    public static func configure(_ config: VoiceCommitConfig) {
        configuration = config
    }
}
