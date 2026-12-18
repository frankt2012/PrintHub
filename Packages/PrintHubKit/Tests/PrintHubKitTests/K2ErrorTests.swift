import XCTest
@testable import PrintHubKit

final class K2ErrorTests: XCTestCase {
    func testKnownErrorByKey() {
        let error = K2ErrorDecoder.decode(key: "fr2836", value: nil)
        XCTAssertEqual(error?.code, "FR2836")
        XCTAssertEqual(error?.title, "CFS Filament Retract / Unload Failed")
        XCTAssertFalse(error?.fix.isEmpty ?? true)
    }

    func testFindsCodeInsideValue() {
        let error = K2ErrorDecoder.decode(key: "0", value: "error CM2789 waste chute")
        XCTAssertEqual(error?.code, "CM2789")
        XCTAssertEqual(error?.title, "Waste Chute / Poop Blockage")
    }

    func testFallsBackByCodeFamily() {
        let error = K2ErrorDecoder.decode(key: "XS9999", value: nil)
        XCTAssertEqual(error?.code, "XS9999")
        XCTAssertEqual(error?.title, "Motion / Sensor Homing Error")
    }

    func testEmptyErrorIsNil() {
        XCTAssertNil(K2ErrorDecoder.decode(key: nil, value: ""))
        XCTAssertNil(K2ErrorDecoder.decode(key: "  ", value: nil))
    }

    func testSnapshotDecodesErrorObject() throws {
        var snapshot = PrinterSnapshot()
        snapshot.merge(try JSONValue.decode("""
        {
          "err": { "errcode": 1, "key": "FR2834", "value": "feed timeout" }
        }
        """))
        XCTAssertTrue(snapshot.hasError)
        XCTAssertEqual(snapshot.k2Error?.code, "FR2834")
        XCTAssertEqual(snapshot.k2Error?.title, "CFS Filament Feeding Timeout")
    }
}
