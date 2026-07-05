import Foundation
import SwiftUI

/// Drives the feedback sheet: recording, review, and submission.
@MainActor
final class FeedbackViewModel: ObservableObject {

    enum Phase: Equatable {
        case notConfigured
        case input
        case submitting
        case success
    }

    @Published var phase: Phase = .input
    @Published var text: String = ""
    @Published var isRecording = false
    @Published var errorMessage: String?
    @Published var widgetName = "Send feedback"
    @Published var showBranding = true
    @Published var speechSupported = true

    private let transcriber = SpeechTranscriber()
    private var config: VoiceCommitConfig?
    private var api: VoiceCommitAPI?
    private var context: [String: String] = [:]

    init() {
        speechSupported = transcriber.isSupported
        transcriber.onTranscript = { [weak self] text in
            self?.text = text
        }
        transcriber.onError = { [weak self] _ in
            self?.isRecording = false
            self?.errorMessage = "Recording stopped unexpectedly. You can type your feedback instead."
        }
    }

    /// Wire up the view model with the active configuration. Call from `.task`.
    func configure(with config: VoiceCommitConfig?, context: [String: String]) {
        self.context = context
        guard let config else {
            phase = .notConfigured
            return
        }
        self.config = config
        self.api = VoiceCommitAPI(config: config)
        if phase == .notConfigured { phase = .input }
    }

    /// Best-effort fetch of remote name / branding. Silently keeps defaults on failure.
    func loadRemoteConfig() async {
        guard let api else { return }
        if let remote = try? await api.fetchConfig() {
            if let name = remote.name, !name.isEmpty { widgetName = name }
            if let branding = remote.showBranding { showBranding = branding }
        }
    }

    // MARK: Recording

    func toggleRecording() async {
        errorMessage = nil
        if isRecording {
            transcriber.stop()
            isRecording = false
            return
        }
        guard transcriber.isSupported else {
            speechSupported = false
            errorMessage = "Voice input isn't available on this device. Please type your feedback."
            return
        }
        let granted = await transcriber.requestAuthorization()
        guard granted else {
            errorMessage = "Microphone and speech access are needed to record. Enable them in Settings, or type your feedback."
            return
        }
        do {
            text = ""
            try transcriber.start()
            isRecording = true
        } catch {
            isRecording = false
            errorMessage = "Couldn't start recording. Please type your feedback instead."
        }
    }

    // MARK: Submit

    func submit() async {
        if isRecording {
            transcriber.stop()
            isRecording = false
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            errorMessage = "Please add some feedback before submitting."
            return
        }
        guard let api else {
            errorMessage = VoiceCommitError.notConfigured.errorDescription
            return
        }

        phase = .submitting
        errorMessage = nil
        do {
            try await api.submitFeedback(transcript: trimmed, context: context)
            phase = .success
        } catch {
            phase = .input
            errorMessage = (error as? VoiceCommitError)?.errorDescription
                ?? "Couldn't submit your feedback. Please try again."
        }
    }

    func cancelRecordingIfNeeded() {
        if isRecording {
            transcriber.stop()
            isRecording = false
        }
    }
}
