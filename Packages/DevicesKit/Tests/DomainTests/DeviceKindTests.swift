@testable import Domain
import Testing

struct DeviceKindTests {
    @Test func hasExactlyTheTwoAPIFamilies() {
        #expect(DeviceKind.allCases == [.video, .alarm])
    }
}
