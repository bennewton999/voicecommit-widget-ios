import XCTest
@testable import VoiceCommitWidget

final class VoiceCommitWidgetTests: XCTestCase {

    func testConfigureSetsConfiguration() {
        VoiceCommitWidget.configure(widgetId: "abc123", domain: "spotter.app")
        let config = VoiceCommitWidget.configuration
        XCTAssertEqual(config?.widgetId, "abc123")
        XCTAssertEqual(config?.domain, "spotter.app")
        XCTAssertEqual(config?.apiURL, VoiceCommitConfig.defaultAPIURL)
    }

    func testDefaultAPIURL() {
        XCTAssertEqual(
            VoiceCommitConfig.defaultAPIURL.absoluteString,
            "https://app.voicecommit.com/api"
        )
    }

    func testDeviceContextSnapshotIsJSONSerializable() throws {
        let snapshot = DeviceContext.snapshot()
        XCTAssertTrue(JSONSerialization.isValidJSONObject(snapshot))
        XCTAssertEqual(snapshot["sdk"] as? String, "voicecommit-widget-ios")
        XCTAssertNotNil(snapshot["platform"])
        XCTAssertNotNil(snapshot["os"])
        // Round-trips through JSON without throwing.
        _ = try JSONSerialization.data(withJSONObject: snapshot, options: [])
    }

    func testUserAgentIncludesSDKVersion() {
        let ua = DeviceContext.userAgent()
        XCTAssertTrue(ua.contains("VoiceCommitWidget-iOS/\(VoiceCommitWidget.version)"))
    }

    func testEmptyTranscriptRejectedBeforeNetwork() async {
        let config = VoiceCommitConfig(widgetId: "test", domain: "example.com")
        let api = VoiceCommitAPI(config: config)
        do {
            _ = try await api.submitFeedback(transcript: "   \n ", context: [:])
            XCTFail("Expected emptyTranscript error")
        } catch let error as VoiceCommitError {
            guard case .emptyTranscript = error else {
                return XCTFail("Expected emptyTranscript, got \(error)")
            }
        } catch {
            XCTFail("Unexpected error type: \(error)")
        }
    }

    func testRemoteConfigDecodesSnakeCase() throws {
        let json = #"{"config":{"name":"Spotter Feedback","theme":"dark","show_branding":false}}"#
        let data = Data(json.utf8)
        struct Envelope: Decodable { let config: RemoteWidgetConfig }
        let config = try JSONDecoder().decode(Envelope.self, from: data).config
        XCTAssertEqual(config.name, "Spotter Feedback")
        XCTAssertEqual(config.theme, "dark")
        XCTAssertEqual(config.showBranding, false)
    }
}
