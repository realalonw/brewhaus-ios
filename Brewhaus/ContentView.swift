import Fixbot
import SwiftUI

/// A tiny coffee shop. Shake the phone, take a screenshot or tap "Report a bug" to tell the team about a problem.
struct ContentView: View {
    @AppStorage("fixbot.link") private var link = ""
    @State private var draftLink = ""
    @State private var connected = false
    @State private var cart = Cart()

    private let products = [
        Product(id: "press", name: "French Press", price: 30),
        Product(id: "grinder", name: "Burr Grinder", price: 45),
        Product(id: "beans", name: "House Beans", price: 18),
    ]

    var body: some View {
        NavigationView {
            List {
                if !connected { linkSection }

                Section("Coffee gear") {
                    ForEach(products) { product in
                        HStack {
                            Text(product.name)
                            Spacer()
                            Text(price(product.price)).foregroundColor(.secondary)
                            Button {
                                cart.add(product)
                                Fixbot.log("added \(product.name) to the cart, subtotal \(price(cart.subtotal))")
                            } label: {
                                Image(systemName: "plus.circle.fill")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Add \(product.name)")
                        }
                    }
                }

                Section("Cart") {
                    if cart.items.isEmpty {
                        Text("Empty").foregroundColor(.secondary)
                    } else {
                        ForEach(Array(cart.items.enumerated()), id: \.offset) { _, item in
                            HStack {
                                Text(item.name)
                                Spacer()
                                Text(price(item.price))
                            }
                        }
                    }
                    Toggle("Discount code SAVE10", isOn: Binding(get: { cart.save10 }, set: { on in
                        cart.save10 = on
                        Fixbot.log("SAVE10 \(on ? "applied" : "removed"), subtotal \(price(cart.subtotal)), total \(price(cart.total))")
                    }))
                    HStack {
                        Text("Total").bold()
                        Spacer()
                        Text(price(cart.total)).bold()
                    }
                }

                Section {
                    Button {
                        Fixbot.showReporter()
                    } label: {
                        Label("Report a bug", systemImage: "ant")
                    }
                    Button {
                        Fixbot.showMyReports()
                    } label: {
                        Label("Your reports", systemImage: "tray")
                    }
                } footer: {
                    Text(connected ? "Or shake the phone anywhere in the app." : "Connect a fixbot tester link below first.")
                }
                .disabled(!connected)

                if connected { linkSection }
            }
            .navigationTitle("Brewhaus")
        }
        .navigationViewStyle(.stack)
        .onAppear {
            draftLink = link
            connected = Fixbot.isConfigured
        }
    }

    /// Where the tester link goes. First on screen until it's connected, then at the bottom.
    private var linkSection: some View {
        Section {
            TextField("https://your-fixbot/r/…", text: $draftLink)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
                .submitLabel(.go)
                .onSubmit(connect)
                .accessibilityLabel("Tester link")
            Button("Connect", action: connect)
        } header: {
            Text("fixbot tester link")
        } footer: {
            Text(connected ? "Connected." : "Copy one from fixbot → Settings → Tester links.")
        }
    }

    private func connect() {
        link = draftLink.trimmingCharacters(in: .whitespacesAndNewlines)
        Fixbot.configure(link: link)
        connected = Fixbot.isConfigured
        Fixbot.log(connected ? "connected to fixbot" : "that tester link didn't work")
    }

    private func price(_ value: Double) -> String {
        String(format: "$%.2f", value)
    }
}
