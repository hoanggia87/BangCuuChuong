import XCTest
@testable import BangCuuChuong

final class GrownUpCheckTests: XCTestCase {
    func testWords() {
        XCTAssertEqual(GrownUpCheck.words(7245), "bảy nghìn hai trăm bốn mươi lăm")
        XCTAssertEqual(GrownUpCheck.words(1921), "một nghìn chín trăm hai mươi mốt")
        XCTAssertEqual(GrownUpCheck.words(3684), "ba nghìn sáu trăm tám mươi tư")
    }

    func testRandomNumberShape() {
        for _ in 0..<500 {
            let n = GrownUpCheck.randomNumber()
            XCTAssertTrue((1000...9999).contains(n))
            XCTAssertNotEqual(n / 100 % 10, 0)
            XCTAssertGreaterThanOrEqual(n / 10 % 10, 2)
            XCTAssertNotEqual(n % 10, 0)
        }
    }
}
