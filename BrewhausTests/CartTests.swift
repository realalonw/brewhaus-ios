import XCTest
@testable import Brewhaus

final class CartTests: XCTestCase {
    private let press = Product(id: "press", name: "French Press", price: 30)
    private let beans = Product(id: "beans", name: "House Beans", price: 18)

    func testEmptyCartCostsNothing() {
        XCTAssertEqual(Cart().total, 0)
    }

    func testSubtotalAddsUpItems() {
        var cart = Cart()
        cart.add(press)
        cart.add(beans)
        XCTAssertEqual(cart.subtotal, 48, accuracy: 0.001)
    }

    func testTotalWithoutCodeIsSubtotal() {
        var cart = Cart()
        cart.add(press)
        XCTAssertEqual(cart.total, 30, accuracy: 0.001)
    }
}
