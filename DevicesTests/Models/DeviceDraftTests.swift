@testable import Devices
import Testing

struct DeviceDraftTests {
    private func video(name: String = "Câmera", serial: String = "ABC123", username: String = "admin", password: String = "x")
        -> DeviceDraft {
        DeviceDraft(name: name, details: .video(VideoInfo(serial: serial, username: username, password: password)))
    }

    private func alarm(name: String = "Central", mac: String = "A0B1C2D3E4F5", password: String = "1234") -> DeviceDraft {
        DeviceDraft(name: name, details: .alarm(AlarmInfo(macAddress: mac, password: password)))
    }

    @Test func test_validDraftsHaveNoIssues() {
        #expect(video().validate().isEmpty)
        #expect(alarm().validate().isEmpty)
        #expect(alarm(password: "123456").validate().isEmpty)
    }

    @Test func test_blankFieldsAreRequired() {
        #expect(video(name: "  ", serial: "", username: " ", password: "").validate() == [
            .name: .required, .serial: .required, .username: .required, .password: .required
        ])
        #expect(alarm(name: "", mac: "", password: "").validate() == [
            .name: .required, .macAddress: .required, .password: .required
        ])
    }

    @Test(arguments: ["123", "12345", "1234567", "12a4", "١٢٣٤"])
    func test_alarmPasswordMustBe4Or6Digits(password: String) {
        #expect(alarm(password: password).validate() == [.password: .invalidAlarmPassword])
    }

    @Test func test_alarmMACMustBeValid() {
        #expect(alarm(mac: "A0B1C2").validate() == [.macAddress: .invalidMACAddress])
    }

    @Test func test_acceptsFormattedMACAndNormalizesItForTheAPI() {
        let draft = alarm(name: "  Casa ", mac: "a0:b1:c2:d3:e4:f5")
        #expect(draft.validate().isEmpty)
        #expect(draft.normalized() == DeviceDraft(
            name: "Casa", details: .alarm(AlarmInfo(macAddress: "A0B1C2D3E4F5", password: "1234"))
        ))
    }

    @Test func test_keepsPasswordsExactlyAsTyped() {
        let draft = video(password: " p@ss ").normalized()
        guard case let .video(info) = draft.details else { Issue.record("expected video"); return }
        #expect(info.password == " p@ss ")
    }

    @Test func test_draftFromDeviceKeepsKindAndData() {
        let device = Device(id: "1", name: "Casa", details: .alarm(AlarmInfo(macAddress: "A0B1C2D3E4F5", password: "1234")))
        let draft = DeviceDraft(device: device)
        #expect(draft.kind == .alarm)
        #expect(draft.name == "Casa")
    }

    @Test func test_enforcesServerLengthLimits() {
        let long = String(repeating: "x", count: 201)
        #expect(video(name: long, serial: "12345678901234", username: long, password: long).validate() == [
            .name: .tooLong(max: 200), .serial: .tooLong(max: 13), .username: .tooLong(max: 200), .password: .tooLong(max: 200)
        ])
        #expect(alarm(name: long).validate() == [.name: .tooLong(max: 200)])
    }

    @Test func test_acceptsValuesAtTheLimits() {
        let max = String(repeating: "x", count: 200)
        #expect(video(name: max, serial: "1234567890123", username: max, password: max).validate().isEmpty)
    }
}
