#if canImport(UIKit)
import SwiftUI
import UIKit

// MARK: - the report sheet

/// A small bottom sheet: one text box with the keyboard already up, the screenshot as a thumbnail, what's attached
/// as chips the tester can tap off, and a round Send button. Details and the optional name sit behind "ⓘ".
struct ReporterView: View {
    let setup: Fixbot.Setup
    let screenshot: UIImage?
    let device: [String: String]
    let logs: [String]
    /// "Report a bug" from a shake or a button; "Feedback on this screen" after a screenshot.
    var title = "Report a bug"
    var placeholder = "What went wrong?"
    let onClose: () -> Void

    @State private var text = ""
    @AppStorage("fixbot.reporterName") private var name = ""
    @State private var includeScreenshot = true
    @State private var includeDetails = true
    @State private var sending = false
    @State private var error: String?
    @State private var sent: StoredReport?
    @State private var following = false
    @State private var showingDetails = false
    @FocusState private var typing: Bool

    private var hasDetails: Bool { !device.isEmpty || !logs.isEmpty }
    private var canSend: Bool { !sending && !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        if let sent {
            if following {
                NavigationView { StatusView(setup: setup, report: sent, onClose: onClose) }.navigationViewStyle(.stack)
            } else {
                SentView(onFollow: {
                    following = true
                    Presenter.expand()
                }, onDone: onClose)
            }
        } else {
            compose
        }
    }

    private var compose: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                FixbotMark(size: 26)
                Text(title).font(.headline)
                Spacer()
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.secondary)
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(Color(.tertiarySystemFill)))
                }
                .accessibilityLabel("Cancel")
            }

            HStack(alignment: .top, spacing: 10) {
                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text(placeholder)
                            .foregroundColor(Color(.placeholderText))
                            .padding(.top, 8)
                            .padding(.leading, 5)
                            .allowsHitTesting(false)
                    }
                    TextEditor(text: $text)
                        .focused($typing)
                        .frame(height: 84)
                        .clearTextBackground()
                        .accessibilityLabel("What happened")
                }
                if let screenshot, includeScreenshot {
                    Image(uiImage: screenshot)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 84)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).stroke(Color(.separator), lineWidth: 0.5))
                        .accessibilityLabel("Screenshot of the screen you were on")
                }
            }
            .padding(8)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color(.systemBackground)))
            // The web app's focused input: an orange edge and a soft orange ring. Always on: the sheet is for typing,
            // and iOS 26 doesn't report a TextEditor's focus reliably.
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Brand.orange.opacity(0.6), lineWidth: 1))
            .overlay(RoundedRectangle(cornerRadius: 15.5, style: .continuous).stroke(Brand.ring, lineWidth: 3).padding(-1.5))

            HStack(spacing: 8) {
                if screenshot != nil { Chip(label: "Screenshot", systemImage: "photo", isOn: $includeScreenshot) }
                if hasDetails { Chip(label: "Device & logs", systemImage: "iphone", isOn: $includeDetails) }
                Button { showingDetails = true } label: {
                    Image(systemName: "info.circle").foregroundColor(.secondary)
                }
                .accessibilityLabel("What's sent, and your name")
                Spacer(minLength: 8)
                sendButton
            }

            if let error {
                Label(error, systemImage: "exclamationmark.triangle").font(.footnote).foregroundColor(.red)
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 18)
        .padding(.bottom, 12)
        .fitSheet()
        // Type straight away: the keyboard comes up with the sheet.
        .onAppear { typing = true }
        // A swipe down closes it, unless that would throw away what they wrote.
        .onChange(of: text) { Presenter.allowSwipeToClose($0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) }
        .sheet(isPresented: $showingDetails) {
            DetailsView(device: device, logs: logs, includeDetails: includeDetails, name: $name)
        }
    }

    private var sendButton: some View {
        Button { Task { await send() } } label: {
            ZStack {
                if canSend || sending {
                    Circle().fill(Brand.gradient).shadow(color: Brand.orange.opacity(0.35), radius: 3, y: 1.5)
                } else {
                    Circle().fill(Color(.tertiarySystemFill))
                }
                if sending {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "arrow.up").font(.system(size: 16, weight: .bold)).foregroundColor(canSend ? .white : .secondary)
                }
            }
            .frame(width: 36, height: 36)
        }
        .disabled(!canSend)
        .accessibilityLabel("Send")
    }

    @MainActor
    private func send() async {
        sending = true
        error = nil
        defer { sending = false }
        let draft = ReportDraft(
            text: text,
            name: name,
            screenshot: includeScreenshot ? screenshot.flatMap(Screenshot.jpeg) : nil,
            device: includeDetails ? device : [:],
            logs: includeDetails ? logs : []
        )
        do {
            let report = try await setup.client.send(draft)
            let stored = StoredReport(reportId: report.reportId, key: report.key, text: String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(140)), date: Date())
            setup.store.add(stored)
            typing = false
            Presenter.allowSwipeToClose(true)
            sent = stored
        } catch {
            self.error = error.localizedDescription
        }
    }
}

private struct SheetHeightKey: PreferenceKey {
    static var defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

extension View {
    /// Sizes the compact sheet to this content's natural height, and keeps it at the top when pulled up.
    func fitSheet() -> some View {
        fixedSize(horizontal: false, vertical: true)
            .background(GeometryReader { Color.clear.preference(key: SheetHeightKey.self, value: $0.size.height) })
            .onPreferenceChange(SheetHeightKey.self) { Presenter.fit(height: $0) }
            .frame(maxHeight: .infinity, alignment: .top)
    }

    /// The text box takes its card's background (iOS 16+; on iOS 15 the card matches the default white).
    @ViewBuilder func clearTextBackground() -> some View {
        if #available(iOS 16.0, *) { scrollContentBackground(.hidden) } else { self }
    }
}

/// What's attached, as a pill the tester taps to leave it out.
struct Chip: View {
    let label: String
    let systemImage: String
    @Binding var isOn: Bool

    var body: some View {
        Button { isOn.toggle() } label: {
            HStack(spacing: 5) {
                Image(systemName: isOn ? systemImage : "minus.circle").font(.system(size: 12, weight: .semibold))
                Text(label).font(.footnote.weight(.medium)).strikethrough(!isOn)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .foregroundColor(isOn ? Brand.text : .secondary)
            .background(Capsule().fill(isOn ? Brand.soft : Color(.tertiarySystemFill)))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityValue(isOn ? "included" : "left out")
        .accessibilityHint("Double-tap to \(isOn ? "leave it out" : "include it")")
    }
}

/// Behind "ⓘ": exactly what goes with the report, and the optional name.
struct DetailsView: View {
    let device: [String: String]
    let logs: [String]
    let includeDetails: Bool
    @Binding var name: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            Form {
                Section {
                    TextField("Your name (optional)", text: $name).textContentType(.name)
                } footer: {
                    Text("Only the team behind this app sees your report. You can follow it after sending.")
                }
                if includeDetails, !device.isEmpty {
                    Section {
                        ForEach(device.sorted(by: { $0.key < $1.key }), id: \.key) { key, value in
                            HStack {
                                Text(key).foregroundColor(.secondary)
                                Spacer()
                                Text(value).multilineTextAlignment(.trailing)
                            }
                            .font(.footnote)
                        }
                    } header: {
                        Text("Device")
                    }
                }
                if includeDetails, !logs.isEmpty {
                    Section {
                        Text(logs.suffix(20).map(Redactor.clean).joined(separator: "\n"))
                            .font(.system(.caption2, design: .monospaced))
                            .textSelection(.enabled)
                    } header: {
                        Text("\(logs.count) recent log \(logs.count == 1 ? "line" : "lines")")
                    } footer: {
                        Text("Emails, tokens and numbers are removed before anything leaves the phone.")
                    }
                }
                if !includeDetails {
                    Text("Device details and app logs are left out.").foregroundColor(.secondary)
                }
            }
            .navigationTitle("What's sent")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .navigationViewStyle(.stack)
        .tint(Brand.orange)
    }
}

/// After sending: a thank-you, and the way to follow it.
struct SentView: View {
    let onFollow: () -> Void
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            FixbotMark(size: 44).padding(.bottom, 2)
            Text("Sent. Thank you!").font(.headline)
            Text("The team has it.").font(.subheadline).foregroundColor(.secondary)
            HStack(spacing: 10) {
                Button(action: onFollow) {
                    Text("Follow it").font(.body.weight(.semibold)).frame(maxWidth: .infinity).padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(.tertiarySystemFill)))
                }
                Button(action: onDone) {
                    Text("Done").font(.body.weight(.semibold)).foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 11)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Brand.gradient))
                }
            }
            .buttonStyle(.plain)
            .padding(.top, 6)
        }
        .padding(20)
        .padding(.top, 8)
        .frame(maxWidth: .infinity)
        .fitSheet()
    }
}

// MARK: - one report's status, and fixbot's question

struct StatusView: View {
    let setup: Fixbot.Setup
    let report: StoredReport
    /// Shown as "Done" when this is the top of the sheet.
    var onClose: (() -> Void)?

    @State private var status: ReportStatus?
    @State private var error: String?
    @State private var answer = ""
    @State private var sending = false
    /// Bumped after answering, which restarts the polling below.
    @State private var round = 0

    var body: some View {
        Form {
            if let status {
                Section {
                    Label {
                        Text(status.label).font(.headline)
                    } icon: {
                        icon(for: status.state)
                    }
                    Text(status.detail).foregroundColor(.secondary)
                }
                Section {
                    Text(status.text)
                    if let followUp = status.followUp {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("fixbot asked: \(followUp.question)").font(.footnote).foregroundColor(.secondary)
                            Text(followUp.answer)
                        }
                    }
                } header: {
                    Text("Your report")
                }
                if status.needsAnswer, let question = status.question {
                    Section {
                        Text(question).font(.body.weight(.semibold))
                        TextEditor(text: $answer)
                            .frame(minHeight: 90)
                            .accessibilityLabel("Your answer")
                        if sending {
                            ProgressView()
                        } else {
                            Button("Send answer") { Task { await sendAnswer() } }
                                .disabled(answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        }
                    } header: {
                        Text("One question for you")
                    }
                }
            } else if error == nil {
                HStack {
                    ProgressView()
                    Text("Checking on your report…").foregroundColor(.secondary)
                }
            }
            if let error {
                Section {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundColor(.red)
                }
            }
        }
        .navigationTitle("Your report")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // (An `if` around a ToolbarItem needs iOS 16; inside one it works on 15.)
            ToolbarItem(placement: .confirmationAction) {
                if let onClose { Button("Done", action: onClose) }
            }
        }
        .task(id: round) { await poll() }
    }

    @ViewBuilder
    private func icon(for state: String) -> some View {
        switch state {
        case "queued": Image(systemName: "clock").foregroundColor(.secondary)
        case "working": ProgressView()
        case "question": Image(systemName: "questionmark.bubble").foregroundColor(.blue)
        case "ready", "shipped": Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
        default: Image(systemName: "person.2").foregroundColor(.secondary)
        }
    }

    /// Checks every few seconds while fixbot is still working on it.
    @MainActor
    private func poll() async {
        while !Task.isCancelled {
            do {
                let next = try await setup.client.status(of: report.sent)
                status = next
                error = nil
                if !next.isInProgress { return }
            } catch {
                self.error = error.localizedDescription
            }
            try? await Task.sleep(nanoseconds: 4_000_000_000)
        }
    }

    @MainActor
    private func sendAnswer() async {
        sending = true
        defer { sending = false }
        do {
            status = try await setup.client.answer(answer.trimmingCharacters(in: .whitespacesAndNewlines), for: report.sent)
            answer = ""
            error = nil
            round += 1
        } catch {
            self.error = error.localizedDescription
        }
    }
}

// MARK: - reports sent from this device

struct MyReportsView: View {
    let setup: Fixbot.Setup
    let onClose: () -> Void
    @State private var reports: [StoredReport] = []

    var body: some View {
        NavigationView {
            List {
                if reports.isEmpty {
                    Text("You haven't sent a report from this app yet. Shake the phone to send one.")
                        .foregroundColor(.secondary)
                }
                ForEach(reports) { report in
                    NavigationLink(destination: StatusView(setup: setup, report: report)) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(report.text).lineLimit(2)
                            Text(report.date, style: .relative).font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Your reports")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done", action: onClose) }
            }
            .onAppear { reports = setup.store.all() }
        }
        .navigationViewStyle(.stack)
    }
}
#endif
