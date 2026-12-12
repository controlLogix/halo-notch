import XCTest
import SwiftUI
@testable import Halo

final class ComponentTests: XCTestCase {
    func testRibbonAtMenuAndDisplaySizes() {
        for size in [16, 18, 24, 68, 256] {
            let unit = CGFloat(size) / 24
            let path = HaloMark().path(in: CGRect(x: 0, y: 0, width: size, height: size))
            for (x, y) in [(5, 4), (19, 4), (12, 12), (5, 20), (19, 20)] {
                XCTAssertTrue(path.contains(CGPoint(x: CGFloat(x) * unit, y: CGFloat(y) * unit)))
            }
            for y in [3, 21] {
                XCTAssertFalse(path.contains(CGPoint(x: 12 * unit, y: CGFloat(y) * unit)))
            }
        }
        XCTAssertTrue(HaloMark.menuImage().isTemplate)
    }

    func testNotchShapeStaysInsideItsRect() {
        let rect = CGRect(x: 0, y: 0, width: 200, height: 32)
        let path = NotchShape(topRadius: 6, bottomRadius: 12).path(in: rect)
        XCTAssertEqual(path.boundingRect.minX, rect.minX, accuracy: 0.5)
        XCTAssertEqual(path.boundingRect.maxX, rect.maxX, accuracy: 0.5)
        XCTAssertLessThanOrEqual(path.boundingRect.maxY, rect.maxY + 0.5)
        // The flared top corners leave the edge columns empty below the top radius.
        XCTAssertFalse(path.contains(CGPoint(x: 1, y: 20)))
        XCTAssertTrue(path.contains(CGPoint(x: 100, y: 16)))
    }

    func testNotchShapeClampsBottomRadiusToHalfHeight() {
        let rect = CGRect(x: 0, y: 0, width: 100, height: 10)
        let path = NotchShape(topRadius: 2, bottomRadius: 50).path(in: rect)
        XCTAssertLessThanOrEqual(path.boundingRect.height, rect.height + 0.5)
    }

    func testColorHexParsesShortAndLongForms() {
        XCTAssertNotNil(Color(hex: "#fff"))
        XCTAssertNotNil(Color(hex: "1a2B3c"))
        XCTAssertNil(Color(hex: "#12345"))
        XCTAssertNil(Color(hex: "zzzzzz"))
    }
}
