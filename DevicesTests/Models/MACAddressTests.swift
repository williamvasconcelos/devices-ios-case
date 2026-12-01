@testable import Devices
import Testing

struct MACAddressTests {
    @Test(arguments: ["A0:B1:C2:D3:E4:F5", "a0-b1-c2-d3-e4-f5", "a0b1.c2d3.e4f5", " A0B1C2D3E4F5 "])
    func test_normalizesCommonFormats(raw: String) {
        #expect(MACAddress.normalize(raw) == "A0B1C2D3E4F5")
        #expect(MACAddress.isValid(raw))
    }

    @Test(arguments: [
        "", "A0B1C2D3E4", "A0B1C2D3E4F5A6", "G0B1C2D3E4F5", "A0:B1:C2:D3:E4:Z5",
        "ＡＢＣＤＥＦ１２３４５６" // full-width letters and digits pass `isHexDigit`, but the API wants ASCII
    ])
    func test_rejectsInvalidValues(raw: String) {
        #expect(!MACAddress.isValid(raw))
    }

    @Test func test_formatsWithColonsForDisplay() {
        #expect(MACAddress.formatted("a0b1c2d3e4f5") == "A0:B1:C2:D3:E4:F5")
    }

    @Test func test_leavesInvalidValuesUntouchedWhenFormatting() {
        #expect(MACAddress.formatted("123") == "123")
    }
}
