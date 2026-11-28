@_exported import FixbotCore
#if canImport(UIKit)
import SwiftUI
import UIKit

/// Shake to report a bug, straight from the app.
///
/// ```swift
/// Fixbot.configure(link: "https://fixbot.example.com/r/AbC123")  // once, at launch
/// Fixbot.log("Checkout tapped, cart total \(total)")              // optional breadcrumbs
/// Fixbot.showReporter()                                           // optional: from a "Report a bug" button
/// ```
public enum Fixbot {
    public static let version = "0.1.0"

    public struct Options {
        /// Open the report sheet when the person shakes the phone.
        public var shakeToReport: Bool
        /// Offer a screenshot of the current screen (the person can leave it out).
        public var attachScreenshot: Bool
        /// Offer device and app details (model, iOS and app version, locale, screen).
        public var attachDeviceInfo: Bool
        /// Offer the lines passed to `Fixbot.log`, with personal data removed.
        public var attachLogs: Bool
        /// After the person takes a screenshot, offer to send feedback about that screen (a small pill, a few seconds).
        public var screenshotToReport: Bool

        public init(shakeToReport: Bool = true, attachScreenshot: Bool = true, attachDeviceInfo: Bool = true, attachLogs: Bool = true, screenshotToReport: Bool = true) {
            self.shakeToReport = shakeToReport
            self.attachScreenshot = attachScreenshot
            self.attachDeviceInfo = attachDeviceInfo
            self.attachLogs = attachLogs
            self.screenshotToReport = screenshotToReport
        }
    }

    struct Setup {
        let client: FixbotClient
        let store: ReportStore
        let options: Options
    }

    @MainActor static var setup: Setup?

    /// Call once at launch with a tester link from fixbot (Settings → Tester links). Calling it again
    /// switches to another link. An invalid link turns reporting off and logs why.
    @MainActor public static func configure(link: String, options: Options = Options()) {
        guard let parsed = FixbotLink(link) else {
            setup = nil
            print("fixbot: \"\(link)\" isn't a tester link. Copy one from fixbot → Settings → Tester links (https://<your fixbot>/r/<token>).")
            return
        }
        setup = Setup(client: FixbotClient(link: parsed), store: ReportStore(token: parsed.token), options: options)
        if options.shakeToReport { ShakeDetector.install() }
        if options.screenshotToReport { ScreenshotPrompt.install() }
    }

    /// Whether `configure(link:)` was called with a valid link.
    @MainActor public static var isConfigured: Bool { setup != nil }

    /// Adds a line to the in-memory log that can go with a report. Safe to call from any thread.
    public static func log(_ message: String) {
        LogBuffer.shared.append(message)
    }

    /// Opens the report sheet, with a screenshot of what's on screen right now.
    @MainActor public static func showReporter() {
        guard let setup else {
            print("fixbot: call Fixbot.configure(link:) first")
            return
        }
        // Take the screenshot before the sheet covers the screen.
        present(setup, screenshot: setup.options.attachScreenshot ? Screenshot.capture() : nil, fromScreenshot: false)
    }

    @MainActor static func present(_ setup: Setup, screenshot: UIImage?, fromScreenshot: Bool) {
        guard !Presenter.isShowing else { return }
        ScreenshotPrompt.dismiss()
        let view = ReporterView(
            setup: setup,
            screenshot: screenshot,
            device: setup.options.attachDeviceInfo ? DeviceInfo.current() : [:],
            logs: setup.options.attachLogs ? LogBuffer.shared.snapshot() : [],
            title: fromScreenshot ? "Feedback on this screen" : "Report a bug",
            placeholder: fromScreenshot ? "What should change here?" : "What went wrong?",
            onClose: { Presenter.dismiss() }
        )
        Presenter.present(view, compact: true)
    }

    /// The person took a screenshot: offer to send feedback about this screen.
    @MainActor static func screenshotTaken() {
        guard let setup, setup.options.screenshotToReport, !Presenter.isShowing else { return }
        let screenshot = setup.options.attachScreenshot ? Screenshot.capture() : nil
        ScreenshotPrompt.show(screenshot: screenshot) {
            present(setup, screenshot: screenshot, fromScreenshot: true)
        }
    }

    /// Shows the reports sent from this device and where each one stands.
    @MainActor public static func showMyReports() {
        guard let setup else {
            print("fixbot: call Fixbot.configure(link:) first")
            return
        }
        guard !Presenter.isShowing else { return }
        Presenter.present(MyReportsView(setup: setup, onClose: { Presenter.dismiss() }))
    }

    @MainActor static func shakeDetected() {
        guard let setup, setup.options.shakeToReport else { return }
        showReporter()
    }
}
#endif
