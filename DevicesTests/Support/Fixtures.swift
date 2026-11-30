@testable import Devices
import Foundation

/// Sample data shared by all tests. Fixed values, so every run sees the same input.
enum Fixture {
    static let camera = Device(
        id: "v1", name: "Câmera Garagem", details: .video(VideoInfo(serial: "ABCDE12345678", username: "admin", password: "1234"))
    )
    static let camera2 = Device(
        id: "v2", name: "Câmera Sala", details: .video(VideoInfo(serial: "ZZZ999", username: "root", password: "abcd"))
    )
    static let alarm = Device(
        id: "a1", name: "Central Casa", details: .alarm(AlarmInfo(macAddress: "A0B1C2D3E4F5", password: "123456"))
    )
    /// Same alarm, marked as favorite on this phone.
    static let favoriteAlarm = Device(id: "a1", name: "Central Casa", details: alarm.details, isFavorite: true)

    static let videoDraft = DeviceDraft(
        name: "Nova câmera",
        details: .video(VideoInfo(serial: "S1", username: "u", password: "p"))
    )
    static let alarmDraft = DeviceDraft(
        name: "Nova central",
        details: .alarm(AlarmInfo(macAddress: "a0:b1:c2:d3:e4:f5", password: "1234"))
    )

    static let config = APIConfiguration(
        baseURL: URL(string: "http://api.test:37025")!,
        token: "test-token"
    )
}
