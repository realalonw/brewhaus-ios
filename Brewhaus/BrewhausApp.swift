import Fixbot
import SwiftUI

@main
struct BrewhausApp: App {
    init() {
        // A real app passes its tester link here, once, at launch. This one asks for it on screen.
        if let link = UserDefaults.standard.string(forKey: "fixbot.link"), !link.isEmpty {
            Fixbot.configure(link: link)
        }
        Fixbot.log("app launched")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
