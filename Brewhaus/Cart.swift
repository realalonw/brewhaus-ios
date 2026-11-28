import Foundation

struct Product: Identifiable, Equatable {
    let id: String
    let name: String
    let price: Double
}

/// What's in the cart and what it costs.
struct Cart {
    private(set) var items: [Product] = []
    /// The SAVE10 code: 10% off the whole order.
    var save10 = false

    mutating func add(_ product: Product) {
        items.append(product)
    }

    var subtotal: Double { items.reduce(0) { $0 + $1.price } }

    var total: Double {
        guard save10 else { return subtotal }
        return max(0, subtotal - 10)
    }
}
