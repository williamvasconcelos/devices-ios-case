import Foundation

/// User input for creating or editing a device, before it reaches the server.
struct DeviceDraft: Hashable, Sendable {
    var name: String
    var details: DeviceDetails

    init(name: String, details: DeviceDetails) {
        self.name = name
        self.details = details
    }

    init(device: Device) {
        self.init(name: device.name, details: device.details)
    }

    var kind: DeviceKind {
        details.kind
    }

    /// Trims text fields and normalizes the MAC address to the API format.
    /// Passwords are kept exactly as typed.
    func normalized() -> DeviceDraft {
        let details: DeviceDetails = switch self.details {
        case let .video(info):
            .video(VideoInfo(serial: info.serial.trimmed, username: info.username.trimmed, password: info.password))
        case let .alarm(info):
            .alarm(AlarmInfo(macAddress: MACAddress.normalize(info.macAddress), password: info.password))
        }
        return DeviceDraft(name: name.trimmed, details: details)
    }

    /// Field-level problems, mirroring the API rules so the user gets feedback before a round trip.
    /// Empty when the draft can be sent.
    func validate() -> [DeviceField: ValidationIssue] {
        var issues: [DeviceField: ValidationIssue] = [:]
        let draft = normalized()
        issues[.name] = Self.check(draft.name, max: DeviceDraftLimits.text)
        switch draft.details {
        case let .video(info):
            issues[.serial] = Self.check(info.serial, max: DeviceDraftLimits.serial)
            issues[.username] = Self.check(info.username, max: DeviceDraftLimits.text)
            issues[.password] = Self.check(info.password, max: DeviceDraftLimits.text)
        case let .alarm(info):
            if info.macAddress.isEmpty {
                issues[.macAddress] = .required
            } else if !MACAddress.isValid(info.macAddress) {
                issues[.macAddress] = .invalidMACAddress
            }
            if info.password.isEmpty {
                issues[.password] = .required
            } else if !Self.isValidAlarmPassword(info.password) {
                issues[.password] = .invalidAlarmPassword
            }
        }
        return issues
    }

    private static func check(_ value: String, max: Int) -> ValidationIssue? {
        if value.isEmpty {
            return .required
        }
        if value.count > max {
            return .tooLong(max: max)
        }
        return nil
    }

    /// API rule: 4 or 6 numeric digits.
    static func isValidAlarmPassword(_ value: String) -> Bool {
        [4, 6].contains(value.count) && value.allSatisfy { $0.isASCII && $0.isNumber }
    }
}
