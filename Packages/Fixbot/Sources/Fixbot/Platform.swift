#if canImport(UIKit)
import ObjectiveC
import SwiftUI
import UIKit

// MARK: - presenting the sheets

@MainActor
enum Presenter {
    private static weak var current: UIViewController?

    static var isShowing: Bool { current?.presentingViewController != nil }

    /// `compact`: a short bottom sheet sized to the report form (it can still be pulled up to full height).
    static func present<V: View>(_ view: V, compact: Bool = false) {
        guard let top = topViewController() else { return }
        let host = UIHostingController(rootView: view.tint(Brand.orange))
        host.view.tintColor = Brand.ui // the text cursor and navigation bar buttons
        host.modalPresentationStyle = .pageSheet
        if compact, let sheet = host.sheetPresentationController {
            if #available(iOS 16.0, *) {
                sheet.detents = [.custom(identifier: fitted) { _ in fittedHeight }, .large()]
            } else {
                sheet.detents = [.medium(), .large()]
            }
            sheet.prefersGrabberVisible = true
            sheet.preferredCornerRadius = 22
            sheet.prefersScrollingExpandsWhenScrolledToEdge = false
            // A swipe down closes the empty form; once there's text, Cancel is the way out.
            host.isModalInPresentation = false
        } else {
            host.isModalInPresentation = true
        }
        current = host
        top.present(host, animated: true)
    }

    @available(iOS 16.0, *)
    private static let fitted = UISheetPresentationController.Detent.Identifier("fixbot.fitted")
    /// The compact sheet's height: what its content measured (`fitSheet`), so an error line or larger text never
    /// pushes the title off the top.
    private static var fittedHeight: CGFloat = 220

    static func fit(height: CGFloat) {
        guard height > 0, abs(height - fittedHeight) > 0.5 else { return }
        fittedHeight = height
        if #available(iOS 16.0, *), let sheet = current?.sheetPresentationController {
            sheet.animateChanges { sheet.invalidateDetents() }
        }
    }

    /// Pull the sheet up to full height (to follow a report after sending it).
    static func expand() {
        guard let sheet = current?.sheetPresentationController else { return }
        sheet.animateChanges { sheet.selectedDetentIdentifier = .large }
    }

    /// Whether a swipe down may close the sheet (not while it holds something the tester wrote).
    static func allowSwipeToClose(_ allowed: Bool) {
        current?.isModalInPresentation = !allowed
    }

    static func dismiss() {
        current?.dismiss(animated: true)
        current = nil
    }

    static func keyWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        // The screenshot pill's overlay is never the app's window: sheets and screenshots belong to the app.
        let windows = (scenes.filter { $0.activationState == .foregroundActive }.flatMap(\.windows) + scenes.flatMap(\.windows))
            .filter { !($0 is PassthroughWindow) }
        return windows.first(where: \.isKeyWindow) ?? windows.first
    }

    static func topViewController() -> UIViewController? {
        var top = keyWindow()?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}

// MARK: - screenshot

@MainActor
enum Screenshot {
    /// The key window as a JPEG, at most 2× scale (about 300–700 KB on a phone).
    static func capture() -> UIImage? {
        guard let window = Presenter.keyWindow() else { return nil }
        let format = UIGraphicsImageRendererFormat(for: window.traitCollection)
        format.scale = min(format.scale, 2)
        let image = UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: false)
        }
        return image
    }

    static func jpeg(_ image: UIImage) -> Data? {
        image.jpegData(compressionQuality: 0.6)
    }
}

// MARK: - feedback after a screenshot

/// When the tester takes a screenshot in the app, a small "Send feedback about this screen?" pill shows at the top
/// for a few seconds; one tap opens the report sheet with that screen attached. Nothing is sent unless they write
/// something and tap Send. (The top, because iOS puts its own screenshot thumbnail in the bottom-left corner.)
@MainActor
enum ScreenshotPrompt {
    private static var observer: NSObjectProtocol?
    private static var window: UIWindow?
    private static var hide: Task<Void, Never>?

    static func install() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: UIApplication.userDidTakeScreenshotNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in Fixbot.screenshotTaken() }
        }
    }

    static func show(screenshot: UIImage?, onTap: @escaping () -> Void) {
        dismiss()
        guard let scene = Presenter.keyWindow()?.windowScene else { return }
        let overlay = PassthroughWindow(windowScene: scene)
        overlay.windowLevel = .alert + 1
        overlay.backgroundColor = .clear
        let host = UIHostingController(rootView: ScreenshotPill(screenshot: screenshot, onTap: {
            dismiss()
            onTap()
        }, onClose: dismiss, onFrame: { [weak overlay] frame in overlay?.interactive = frame }))
        host.view.backgroundColor = .clear
        overlay.rootViewController = host
        overlay.isHidden = false
        window = overlay
        hide = Task {
            // Count only time the app is on screen: the system's own screenshot preview may cover it at first.
            var onScreen: UInt64 = 0
            while onScreen < 6_000_000_000 {
                try? await Task.sleep(nanoseconds: 250_000_000)
                if Task.isCancelled { return }
                if UIApplication.shared.applicationState == .active { onScreen += 250_000_000 }
            }
            dismiss()
        }
    }

    static func dismiss() {
        hide?.cancel()
        hide = nil
        window?.isHidden = true
        window = nil
    }
}

/// Only the pill takes touches; everywhere else goes through to the app. (SwiftUI answers hit tests with its one
/// hosting view, so the pill reports where it is instead.)
final class PassthroughWindow: UIWindow {
    var interactive: CGRect = .zero

    // A tap would otherwise make the overlay the key window, and the sheet would open on it (and vanish with it).
    override var canBecomeKey: Bool { false }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard interactive.insetBy(dx: -6, dy: -6).contains(point) else { return nil }
        return super.hitTest(point, with: event)
    }
}

struct PillFrameKey: PreferenceKey {
    static var defaultValue: CGRect = .zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        let next = nextValue()
        if next != .zero { value = next }
    }
}

struct ScreenshotPill: View {
    let screenshot: UIImage?
    let onTap: () -> Void
    let onClose: () -> Void
    /// Where the pill is, in window coordinates, so only it takes touches.
    let onFrame: (CGRect) -> Void
    @State private var shown = false

    var body: some View {
        VStack {
            HStack(spacing: 10) {
                Button(action: onTap) {
                    HStack(spacing: 12) {
                        if let screenshot {
                            Image(uiImage: screenshot).resizable().scaledToFill().frame(width: 26, height: 40)
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous).stroke(Color(.separator), lineWidth: 0.5))
                                .overlay(FixbotMark(size: 16).offset(x: 6, y: 6), alignment: .bottomTrailing)
                        } else {
                            FixbotMark(size: 24)
                        }
                        Text("Send feedback about this screen?").font(.subheadline.weight(.semibold)).foregroundColor(.primary)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Send feedback about this screen")
                Button(action: onClose) {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .bold)).foregroundColor(.secondary)
                        .frame(width: 24, height: 24).background(Circle().fill(Color(.tertiarySystemFill)))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("No thanks")
            }
            .padding(.leading, 10)
            .padding(.trailing, 8)
            .padding(.vertical, 8)
            // Raised gray in dark mode (systemBackground is black there, and the pill would vanish on a dark app).
            .background(Capsule().fill(Color(.tertiarySystemBackground)).shadow(color: .black.opacity(0.18), radius: 14, y: 5))
            .overlay(Capsule().stroke(Color(.separator).opacity(0.6), lineWidth: 0.5))
            .background(GeometryReader { g in Color.clear.preference(key: PillFrameKey.self, value: g.frame(in: .global)) })
            .padding(.top, 6)
            .offset(y: shown ? 0 : -140)
            .gesture(DragGesture(minimumDistance: 10).onEnded { if $0.translation.height < -20 { onClose() } })
            Spacer()
        }
        .onPreferenceChange(PillFrameKey.self, perform: onFrame)
        .onAppear { withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { shown = true } }
    }
}

// MARK: - device details

@MainActor
enum DeviceInfo {
    static func current() -> [String: String] {
        var info: [String: String] = [:]
        info["model"] = modelIdentifier()
        info["os"] = "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)"
        let bundle = Bundle.main
        let version = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let build = bundle.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "?"
        info["app"] = "\(version) (\(build))"
        if let id = bundle.bundleIdentifier { info["bundle"] = id }
        info["locale"] = Locale.current.identifier
        if let window = Presenter.keyWindow() {
            info["screen"] = "\(Int(window.bounds.width))×\(Int(window.bounds.height)) pt"
            switch window.windowScene?.interfaceOrientation {
            case .landscapeLeft?, .landscapeRight?: info["orientation"] = "landscape"
            default: info["orientation"] = "portrait"
            }
        }
        if ProcessInfo.processInfo.isLowPowerModeEnabled { info["low power"] = "on" }
        info["sdk"] = "fixbot-ios \(Fixbot.version)"
        return info
    }

    /// e.g. "iPhone16,2"; in the simulator, the simulated model.
    static func modelIdentifier() -> String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return "\(simulated) (Simulator)" }
        var system = utsname()
        uname(&system)
        return withUnsafeBytes(of: &system.machine) { raw in
            String(decoding: raw.prefix(while: { $0 != 0 }), as: UTF8.self)
        }
    }
}

// MARK: - shake to report

/// Watches for the shake gesture by wrapping `UIWindow.motionEnded(_:with:)`. The app's own handling of
/// shakes keeps working: the original method still runs.
@MainActor
enum ShakeDetector {
    private static var installed = false

    static func install() {
        guard !installed else { return }
        installed = true
        let window: AnyClass = UIWindow.self
        let original = #selector(UIResponder.motionEnded(_:with:))
        let replacement = #selector(UIWindow.fixbot_motionEnded(_:with:))
        guard let replacementMethod = class_getInstanceMethod(window, replacement) else { return }
        if class_addMethod(window, original, method_getImplementation(replacementMethod), method_getTypeEncoding(replacementMethod)) {
            // UIWindow inherited motionEnded from UIResponder: our method is now UIWindow's, so the
            // replacement selector has to lead back to UIResponder's original.
            if let inherited = class_getInstanceMethod(UIResponder.self, original) {
                class_replaceMethod(window, replacement, method_getImplementation(inherited), method_getTypeEncoding(inherited))
            }
        } else if let originalMethod = class_getInstanceMethod(window, original) {
            method_exchangeImplementations(originalMethod, replacementMethod)
        }
    }
}

extension UIWindow {
    @objc func fixbot_motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake { Fixbot.shakeDetected() }
        // After the swap, this calls the original implementation.
        fixbot_motionEnded(motion, with: event)
    }
}
#endif
