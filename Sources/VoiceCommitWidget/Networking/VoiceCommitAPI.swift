import Foundation

/// Errors surfaced by the VoiceCommit API client.
public enum VoiceCommitError: LocalizedError {
    case notConfigured
    case emptyTranscript
    case server(status: Int, message: String?)
    case invalidResponse
    case transport(Error)

    public var errorDescription: String? {
        switch self {
        case .notConfigured:
            return "VoiceCommit is not configured. Call VoiceCommitWidget.configure(...) at launch."
        case .emptyTranscript:
            return "Please add some feedback before submitting."
        case .server(let status, let message):
            return message ?? "The server rejected the request (\(status))."
        case .invalidResponse:
            return "Received an unexpected response from VoiceCommit."
        case .transport(let error):
            return error.localizedDescription
        }
    }
}

/// Remote widget configuration (name, branding) fetched from `/widget/{id}/config`.
struct RemoteWidgetConfig: Decodable {
    let name: String?
    let theme: String?
    let showBranding: Bool?

    enum CodingKeys: String, CodingKey {
        case name
        case theme
        case showBranding = "show_branding"
    }
}

private struct RemoteConfigEnvelope: Decodable {
    let config: RemoteWidgetConfig
}

/// Result of a successful feedback submission.
public struct FeedbackResult: Decodable, Sendable {
    public let success: Bool
    public let message: String?
    public let feedbackId: String?
    public let githubUrl: String?

    enum CodingKeys: String, CodingKey {
        case success
        case message
        case feedbackId = "feedback_id"
        case githubUrl = "github_url"
    }
}

/// Thin async client over the VoiceCommit widget REST endpoints.
///
/// Mirrors what the web widget does, adapted for native:
/// - `GET  {api}/widget/{id}/config`  → optional name / branding
/// - `POST {api}/widget/{id}/submit`  → the feedback itself
///
/// Both requests carry an `Origin: https://<domain>` header so the server authorizes
/// them against the widget's allowed-domains list (there is no browser origin natively).
struct VoiceCommitAPI {
    let config: VoiceCommitConfig
    var session: URLSession = .shared

    private var originHeader: String { "https://\(config.domain)" }

    // MARK: Config

    func fetchConfig() async throws -> RemoteWidgetConfig {
        let url = config.apiURL
            .appendingPathComponent("widget")
            .appendingPathComponent(config.widgetId)
            .appendingPathComponent("config")

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(originHeader, forHTTPHeaderField: "Origin")

        let (data, response) = try await perform(request)
        try Self.validate(response, data: data)
        do {
            return try JSONDecoder().decode(RemoteConfigEnvelope.self, from: data).config
        } catch {
            throw VoiceCommitError.invalidResponse
        }
    }

    // MARK: Submit

    /// Submit feedback. `context` is merged into the device snapshot and stored as metadata.
    @discardableResult
    func submitFeedback(transcript: String, context: [String: String]) async throws -> FeedbackResult {
        let trimmed = transcript.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw VoiceCommitError.emptyTranscript }

        let url = config.apiURL
            .appendingPathComponent("widget")
            .appendingPathComponent(config.widgetId)
            .appendingPathComponent("submit")

        var comprehensive = DeviceContext.snapshot()
        if !context.isEmpty {
            comprehensive["user_context"] = context
        }

        let body: [String: Any] = [
            "transcript": trimmed,
            "domain": config.domain,
            "user_agent": DeviceContext.userAgent(),
            "comprehensive_data": comprehensive
        ]

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(originHeader, forHTTPHeaderField: "Origin")
        request.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])

        let (data, response) = try await perform(request)
        try Self.validate(response, data: data)
        do {
            return try JSONDecoder().decode(FeedbackResult.self, from: data)
        } catch {
            // The endpoint returned 2xx but an unexpected shape — treat as success.
            return FeedbackResult(success: true, message: nil, feedbackId: nil, githubUrl: nil)
        }
    }

    // MARK: Helpers

    private func perform(_ request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await session.data(for: request)
        } catch {
            throw VoiceCommitError.transport(error)
        }
    }

    private static func validate(_ response: URLResponse, data: Data) throws {
        guard let http = response as? HTTPURLResponse else {
            throw VoiceCommitError.invalidResponse
        }
        guard (200..<300).contains(http.statusCode) else {
            throw VoiceCommitError.server(status: http.statusCode, message: extractError(from: data))
        }
    }

    private static func extractError(from data: Data) -> String? {
        guard
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let message = json["error"] as? String
        else { return nil }
        return message
    }
}
