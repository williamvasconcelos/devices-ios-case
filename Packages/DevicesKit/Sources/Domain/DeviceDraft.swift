import Foundation

/// User input for creating or editing a device, before it reaches the server.
public struct DeviceDraft: Hashable, Sendable {
    public var name: String
    public var details: Device.Details

    public init(name: String, details: Device.Details) {
        self.name = name
        self.details = details
    }

    public init(device: Device) {
        self.init(name: device.name, details: device.details)
    }

    public var kind: DeviceKind {
        details.kind
    }

    /// Trims text fields and normalizes the MAC address to the API format.
    /// Passwords are kept exactly as typed.
    public func normalized() -> DeviceDraft {
        let details: Device.Details = switch self.details {
        case let .video(info):
            .video(VideoInfo(serial: info.serial.trimmed, username: info.username.trimmed, password: info.password))
        case let .alarm(info):
            .alarm(AlarmInfo(macAddress: MACAddress.normalize(info.macAddress), password: info.password))
        }
        return DeviceDraft(name: name.trimmed, details: details)
    }

    /// Field-level problems, mirroring the API rules so the user gets feedback before a round trip.
    /// Empty when the draft can be sent.
    public func validate() -> [DeviceField: ValidationIssue] {
        var issues: [DeviceField: ValidationIssue] = [:]
        let draft = normalized()
        if draft.name.isEmpty {
            issues[.name] = .required
        }
        switch draft.details {
        case let .video(info):
            if info.serial.isEmpty {
                issues[.serial] = .required
            }
            if info.username.isEmpty {
                issues[.username] = .required
            }
            if info.password.isEmpty {
                issues[.password] = .required
            }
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

    /// API rule: 4 or 6 numeric digits.
    static func isValidAlarmPassword(_ value: String) -> Bool {
        [4, 6].contains(value.count) && value.allSatisfy { $0.isASCII && $0.isNumber }
    }
}

public enum DeviceField: String, Hashable, Sendable, CaseIterable {
    case name, serial, username, password, macAddress
}

public enum ValidationIssue: Hashable, Sendable {
    case required
    case invalidMACAddress
    case invalidAlarmPassword
}

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
