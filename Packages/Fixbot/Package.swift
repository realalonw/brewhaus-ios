// swift-tools-version:5.9
// fixbot for iOS: shake to report a bug from inside an app, with a screenshot, device details and recent
// app logs attached, then follow the report and answer fixbot's question without leaving the app.
import PackageDescription

let package = Package(
    name: "Fixbot",
    platforms: [.iOS(.v15), .macOS(.v12)],
    products: [
        .library(name: "Fixbot", targets: ["Fixbot"]),
    ],
    targets: [
        // Talking to fixbot, cleaning logs, remembering reports. No UIKit, so it's tested on the Mac.
        .target(name: "FixbotCore"),
        // Shake detection, screenshots and the report screens (iOS only).
        .target(
            name: "Fixbot",
            dependencies: ["FixbotCore"],
            resources: [.copy("PrivacyInfo.xcprivacy")]
        ),
        .testTarget(name: "FixbotCoreTests", dependencies: ["FixbotCore"]),
    ]
)
