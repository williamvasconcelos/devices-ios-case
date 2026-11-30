@testable import Devices
import Testing

struct DeviceFilterTests {
    private let devices = [
        Device(
            id: "1",
            name: "Câmera Garagem",
            details: .video(VideoInfo(serial: "S1", username: "u", password: "p")),
            isFavorite: true
        ),
        Device(id: "2", name: "Câmera Sala", details: .video(VideoInfo(serial: "S2", username: "u", password: "p"))),
        Device(
            id: "3",
            name: "Central Casa",
            details: .alarm(AlarmInfo(macAddress: "A0B1C2D3E4F5", password: "1234")),
            isFavorite: true
        )
    ]

    @Test(arguments: [
        (DeviceFilter.all, ["1", "2", "3"]),
        (.favorites, ["1", "3"]),
        (.video, ["1", "2"]),
        (.alarm, ["3"])
    ])
    func test_chipsFilterByKindAndFavorite(filter: DeviceFilter, expected: [String]) {
        #expect(devices.filtered(by: filter, search: "").map(\.id) == expected)
    }

    @Test func test_searchIgnoresCaseAndAccents() {
        #expect(devices.filtered(by: .all, search: "camera").map(\.id) == ["1", "2"])
        #expect(devices.filtered(by: .all, search: "  SALA ").map(\.id) == ["2"])
    }

    @Test func test_searchAndChipCombine() {
        #expect(devices.filtered(by: .favorites, search: "câmera").map(\.id) == ["1"])
    }

    @Test func test_noMatchesGivesEmptyList() {
        #expect(devices.filtered(by: .alarm, search: "garagem").isEmpty)
    }
}
