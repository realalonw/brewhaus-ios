# fixbot for iOS

Let people report bugs and send feedback from inside your app. They shake the phone, take a screenshot, or tap a "Report a bug" button you add, type a line, and send it. fixbot attaches a screenshot, device details and recent app logs. The reporter can follow their report and answer fixbot's question without leaving the app.

Reports go to the organization and repository of a fixbot **tester link**: on your fixbot site, open Settings → Tester links → New link, and copy it.

## Add it to your app

Requires iOS 15 or newer.

**1. Add the package.** In Xcode, choose File → Add Package Dependencies → Add Local…, and pick this `sdk/ios` folder. Add the `Fixbot` library to your app target.

Swift Package Manager only takes packages from the root of a git repository. To add fixbot by URL instead, publish this folder as its own repository, for example `fixbot-ios`, and add that URL.

**2. Configure it once, at launch:**

```swift
import Fixbot

@main
struct MyApp: App {
    init() {
        Fixbot.configure(link: "https://fixbot.example.com/r/AbC123")
    }
    var body: some Scene { WindowGroup { ContentView() } }
}
```

Shaking the phone now opens the report sheet: a small sheet at the bottom of the screen, with the cursor already in the text box. It covers as little of the app as it can, grows to fit its content, and can be dragged up, or swiped away while it's empty. It wears fixbot's look whatever the app's colours (the orange check mark, an orange-edged text box, an orange Send button), so testers know it's the way to reach the team.

Taking a screenshot shows a small "Send feedback about this screen?" prompt at the top of the screen for a few seconds. One tap opens the same sheet with that screen attached. The rest of the app keeps working while the prompt is up, and it goes away on its own.

**3. Optional:**

```swift
Fixbot.log("Checkout tapped, cart total \(total)")   // breadcrumbs that go with a report
Fixbot.showReporter()                                 // e.g. from a "Report a bug" button
Fixbot.showMyReports()                                // the reports sent from this device
Fixbot.configure(link: link, options: .init(shakeToReport: false, attachLogs: false, screenshotToReport: false))
```

## What gets sent, and when

Nothing leaves the device until the person taps **Send**. Before that, they see what's attached: a thumbnail of the screenshot and a chip each for the screenshot and for the device details and logs. Tapping a chip leaves that out. **ⓘ** shows exactly what the details and logs contain, and is where they can add their name.

- **What they wrote**, and their name if they give one.
- **A screenshot** of the screen they were on: taken when the sheet opens (or, from the screenshot prompt, when they took their screenshot), as a JPEG at 2× scale or less. fixbot draws the app's own window; it never reads their photo library.
- **Device details:** model, iOS version, app version and build, bundle id, locale, screen size and orientation.
- **App logs:** the last 300 lines passed to `Fixbot.log`, kept in memory only. Emails, credentials, tokens, card and phone numbers, IP addresses and long ids are removed on the device. The server removes them again before anything is stored or shown to a model.

On the team's side, the run page shows the screenshot, the device and the logs. The models that triage and fix the report see them too.

Reports are sent over HTTPS. Plain `http` is accepted only for a fixbot running on the same machine or the local network, for trying it out. The package includes a privacy manifest (`PrivacyInfo.xcprivacy`) that declares the data above and why UserDefaults is used: to remember the reports sent from this device and the reporter's name.

A tester link is public by design: anyone who has it can send reports, within the site's rate limits. To cut off old builds, turn the link off in fixbot and ship a new one.

## Try it

`Example/FixbotExample.xcodeproj` is a small coffee shop with a planted bug: the SAVE10 code takes $10 off instead of 10%. Run it in the simulator, paste a tester link, add some items, turn on SAVE10, and report it.

To try it against a fixbot on your Mac, run `fixbot serve` (or the test site in `README.md`) and use a link like `http://localhost:4545/r/<token>`. The simulator reaches your Mac's localhost directly.

## Develop

```bash
swift test                    # the core: links, the API client, log cleaning (runs on the Mac)
xcodebuild -scheme Fixbot -destination 'generic/platform=iOS Simulator' build
```
