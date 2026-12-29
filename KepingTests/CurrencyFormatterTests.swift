import XCTest
@testable import Keping

final class CurrencyFormatterTests: XCTestCase {
    func testFormatIDR() {
        XCTAssertEqual(CurrencyFormatter.format(1_500_000), "Rp 1.500.000")
        XCTAssertEqual(CurrencyFormatter.format(0), "Rp 0")
        XCTAssertEqual(CurrencyFormatter.format(-250_000), "-Rp 250.000")
        XCTAssertEqual(CurrencyFormatter.format(500_000, showSign: true), "+Rp 500.000")
    }

    func testParseIDRVariants() {
        XCTAssertEqual(CurrencyFormatter.parseIDR("100.000,00"), 100_000)
        XCTAssertEqual(CurrencyFormatter.parseIDR("100.000"), 100_000)
        XCTAssertEqual(CurrencyFormatter.parseIDR("100,000"), 100_000)
        XCTAssertEqual(CurrencyFormatter.parseIDR("100,000.00"), 100_000)
        XCTAssertEqual(CurrencyFormatter.parseIDR("Rp 100.000,-"), 100_000)
        XCTAssertEqual(CurrencyFormatter.parseIDR("Rp 1.500.000"), 1_500_000)
        XCTAssertEqual(CurrencyFormatter.parseIDR("IDR 250.000,00"), 250_000)
        XCTAssertEqual(CurrencyFormatter.parseIDR("IDR 1,250,000.00"), 1_250_000)
        XCTAssertEqual(CurrencyFormatter.parseIDR("75000.00"), 75_000)
        XCTAssertEqual(CurrencyFormatter.parseIDR("45.500"), 45_500)
        XCTAssertNil(CurrencyFormatter.parseIDR("   "))
    }
}
