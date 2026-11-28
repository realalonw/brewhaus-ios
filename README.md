# Brewhaus

A tiny coffee-shop iOS app for trying [fixbot](https://github.com/realalonw/fixbot) end to end: a tester reports a bug from inside the app, fixbot triages it and files an issue, a team member approves, and fixbot writes a failing test, fixes the code and proves it in this repo's GitHub Actions.

The app has a known bug to report. Add some items, turn on the SAVE10 code, and look at the total.

## Run it

Open `Brewhaus.xcodeproj` in Xcode and run the **Brewhaus** scheme on a simulator or your iPhone. The first screen asks for a fixbot tester link (fixbot → Settings → Tester links). After that, shake the phone, take a screenshot, or tap **Report a bug**.

The fixbot SDK is included as a local package in `Packages/Fixbot` (a copy of `sdk/ios` from the fixbot repo).

## Tests

`BrewhausTests` holds the unit tests. Run them with ⌘U, or:

```bash
xcodebuild test -project Brewhaus.xcodeproj -scheme Brewhaus -destination 'platform=iOS Simulator,name=iPhone 17'
```
