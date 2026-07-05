# VoiceCommit Widget (iOS)

Native Swift SDK for the VoiceCommit voice-feedback widget — the iOS counterpart to the
web `@voicecommit/widget` package. Drop a voice (or typed) feedback sheet into any
SwiftUI app; submissions land in the same VoiceCommit dashboard, AI analysis, and
notification pipeline as the web widget.

![Platforms](https://img.shields.io/badge/iOS-16%2B%20%7C%20macOS-blue)
![Swift](https://img.shields.io/badge/Swift-5.9%2B-orange)

## Why native instead of embedding the web widget

The web widget relies on the browser Web Speech API and DOM, which don't exist in a
native app (and `WKWebView` doesn't support the Web Speech API on iOS). This SDK is a
thin native client over the same REST endpoints, using on-device `SFSpeechRecognizer`
for transcription — no webview, no JS.

## Install

Swift Package Manager. Note: SPM resolves a remote dependency from a git repo's **root**
`Package.swift`, and can't point at a subdirectory of a repo. Because this package
currently lives inside the `voicecommit` monorepo, pick one of:

**A. Dedicated repo (recommended for versioned releases).** Once this package lives in its
own repo (e.g. `voicecommit-widget-ios`) with tagged releases:

```swift
.package(url: "https://github.com/bennewton999/voicecommit-widget-ios.git", from: "1.0.0")
```

**B. Local path (side-by-side checkouts).** If the consuming app and the `voicecommit`
repo are cloned next to each other:

```swift
.package(path: "../voicecommit/voicecommit-widget-ios")
```

**C. Git submodule.** Vendor this folder into the app as a submodule, then reference it
with a local `.package(path:)`.

Then add `VoiceCommitWidget` to your target's dependencies. In Xcode you can also use
**File → Add Package Dependencies…** with the git URL (option A) or **Add Local…** (B/C).

## Dashboard setup (one time)

1. In the VoiceCommit dashboard, create a widget. Choose the submission type
   (`feedback-dashboard`, or `github-issue` to open issues in your repo).
2. Add an entry to the widget's **allowed domains**. Native apps have no real origin,
   so pick a stable identifier for the app — e.g. `spotter.app`. This string is how the
   SDK authenticates; the SDK sends it as both the request body `domain` and an
   `Origin: https://<domain>` header.
3. Copy the **widget id**.

> Rate limits are per-domain. Since every install shares the same `domain`, they share
> one bucket. Make sure the widget owner's account is on a paid tier before shipping, or
> free-tier limits (25 submissions/month combined) will start returning `429`.

## Required Info.plist keys

Voice capture needs both permissions. Add to the host app's `Info.plist`:

```xml
<key>NSMicrophoneUsageDescription</key>
<string>Record your spoken feedback.</string>
<key>NSSpeechRecognitionUsageDescription</key>
<string>Transcribe your spoken feedback.</string>
```

Users who deny permission (or are on a device without speech support) automatically fall
back to a text field.

## Usage

Configure once at launch:

```swift
import VoiceCommitWidget

@main
struct SpotterApp: App {
    init() {
        VoiceCommitWidget.configure(widgetId: "YOUR_WIDGET_ID", domain: "spotter.app")
    }
    // ...
}
```

Present the sheet anywhere:

```swift
struct SettingsView: View {
    @State private var showFeedback = false

    var body: some View {
        Button("Send feedback") { showFeedback = true }
            .voiceCommitFeedbackSheet(
                isPresented: $showFeedback,
                context: ["screen": "settings", "userId": currentUser.id]
            )
    }
}
```

Or present `VoiceCommitFeedbackView` yourself (sheet, `fullScreenCover`, push):

```swift
.sheet(isPresented: $showFeedback) {
    VoiceCommitFeedbackView(context: ["screen": "workout"])
}
```

### Context

The `context` dictionary is stored with the feedback and fed into the server-side AI
analysis. Use it for anything that helps you triage — user id, current screen, plan tier,
workout id, etc. Device and app metadata (app version, build, OS, device model, locale)
are collected automatically.

## API surface

| Symbol | Purpose |
| --- | --- |
| `VoiceCommitWidget.configure(widgetId:domain:apiURL:theme:)` | One-time setup |
| `VoiceCommitFeedbackView(context:)` | The feedback sheet view |
| `.voiceCommitFeedbackSheet(isPresented:context:)` | Convenience modifier |
| `VoiceCommitTheme` | `.light` / `.dark` / `.system` |
| `VoiceCommitError` | Typed errors (not thrown from the UI; surfaced inline) |

## How it maps to the backend

- `GET  {apiURL}/widget/{widgetId}/config` → optional widget name & branding
- `POST {apiURL}/widget/{widgetId}/submit` → `{ transcript, domain, user_agent, comprehensive_data }`

No API key is required; the `domain` (allowed-domain match) is the credential. `apiURL`
defaults to `https://app.voicecommit.com/api` and can be overridden for staging.

## Development

```bash
swift build      # builds the macOS slice
swift test       # runs unit tests
xcodebuild -scheme VoiceCommitWidget -destination 'generic/platform=iOS' build
```
