import SwiftUI

/// A self-contained voice feedback sheet — the native equivalent of the web widget's modal.
///
/// Present it however you like (sheet, fullScreenCover, push). It reads the configuration
/// set via ``VoiceCommitWidget/configure(widgetId:domain:apiURL:theme:)``.
///
/// ```swift
/// .sheet(isPresented: $show) {
///     VoiceCommitFeedbackView(context: ["screen": "workout"])
/// }
/// ```
public struct VoiceCommitFeedbackView: View {

    private let context: [String: String]
    private let accent = Color(red: 1.0, green: 0.557, blue: 0.251) // #FF8E40 — VoiceCommit orange

    @StateObject private var model = FeedbackViewModel()
    @Environment(\.dismiss) private var dismiss

    /// - Parameter context: Arbitrary key/value context stored with the feedback and
    ///   fed to the server-side AI analysis (e.g. `["userId": ..., "screen": ...]`).
    public init(context: [String: String] = [:]) {
        self.context = context
    }

    public var body: some View {
        NavigationStack {
            content
                .padding(24)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .navigationTitle(model.widgetName)
                .toolbarTitleDisplayModeInline()
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            model.cancelRecordingIfNeeded()
                            dismiss()
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        if model.phase == .input {
                            Button("Submit") { Task { await model.submit() } }
                                .disabled(model.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                                .fontWeight(.semibold)
                        }
                    }
                }
        }
        .preferredColorScheme(preferredScheme)
        .task {
            model.configure(with: VoiceCommitWidget.configuration, context: context)
            await model.loadRemoteConfig()
        }
        .onChange(of: model.phase) { newValue in
            if newValue == .success {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { dismiss() }
            }
        }
    }

    // MARK: Phases

    @ViewBuilder
    private var content: some View {
        switch model.phase {
        case .notConfigured:
            messageState(
                systemImage: "exclamationmark.triangle",
                title: "Not configured",
                subtitle: "Call VoiceCommitWidget.configure(...) at app launch."
            )
        case .submitting:
            VStack(spacing: 16) {
                ProgressView()
                    .controlSize(.large)
                Text("Sending your feedback…")
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 220)
        case .success:
            messageState(
                systemImage: "checkmark.circle.fill",
                title: "Thank you!",
                subtitle: "Your feedback was sent.",
                tint: .green
            )
        case .input:
            inputState
        }
    }

    private var inputState: some View {
        VStack(spacing: 20) {
            if model.speechSupported {
                recorder
            }

            if !model.text.isEmpty || !model.speechSupported {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your feedback")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    TextEditor(text: $model.text)
                        .frame(minHeight: 120)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                        )
                        .overlay(alignment: .topLeading) {
                            if model.text.isEmpty {
                                Text("Type your feedback, bug report, or feature request…")
                                    .foregroundStyle(.tertiary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 16)
                                    .allowsHitTesting(false)
                            }
                        }
                }
            }

            if let error = model.errorMessage {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            Spacer(minLength: 0)

            if model.showBranding {
                branding
            }
        }
    }

    private var recorder: some View {
        VStack(spacing: 12) {
            Button {
                Task { await model.toggleRecording() }
            } label: {
                ZStack {
                    Circle()
                        .fill(model.isRecording ? Color.red : accent)
                        .frame(width: 84, height: 84)
                        .shadow(color: (model.isRecording ? Color.red : accent).opacity(0.35),
                                radius: model.isRecording ? 16 : 8)
                    Image(systemName: model.isRecording ? "stop.fill" : "mic.fill")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(.white)
                }
                .scaleEffect(model.isRecording ? 1.06 : 1.0)
                .animation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true),
                           value: model.isRecording)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.isRecording ? "Stop recording" : "Start recording")

            Text(model.isRecording ? "Recording… tap to stop" : "Tap to record your feedback")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    private var branding: some View {
        HStack(spacing: 4) {
            Text("Powered by")
                .foregroundStyle(.tertiary)
            Text("VoiceCommit")
                .foregroundStyle(accent)
        }
        .font(.caption)
        .frame(maxWidth: .infinity)
    }

    private func messageState(
        systemImage: String,
        title: String,
        subtitle: String,
        tint: Color = .secondary
    ) -> some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 48))
                .foregroundStyle(tint)
            Text(title)
                .font(.headline)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity, minHeight: 220)
    }

    private var preferredScheme: ColorScheme? {
        switch VoiceCommitWidget.configuration?.theme ?? .system {
        case .light: return .light
        case .dark: return .dark
        case .system: return nil
        }
    }
}

// MARK: - Cross-version toolbar title helper

private extension View {
    /// `.navigationBarTitleDisplayMode(.inline)` is iOS-only; keep the view portable.
    @ViewBuilder
    func toolbarTitleDisplayModeInline() -> some View {
        #if os(iOS)
        self.navigationBarTitleDisplayMode(.inline)
        #else
        self
        #endif
    }
}
