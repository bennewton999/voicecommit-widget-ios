import SwiftUI

public extension View {
    /// Presents the VoiceCommit feedback sheet when `isPresented` is true.
    ///
    /// ```swift
    /// .voiceCommitFeedbackSheet(isPresented: $showFeedback,
    ///                           context: ["screen": "workout"])
    /// ```
    func voiceCommitFeedbackSheet(
        isPresented: Binding<Bool>,
        context: [String: String] = [:]
    ) -> some View {
        sheet(isPresented: isPresented) {
            VoiceCommitFeedbackView(context: context)
        }
    }
}
