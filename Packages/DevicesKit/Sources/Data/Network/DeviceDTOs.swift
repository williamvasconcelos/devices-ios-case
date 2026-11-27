import Domain

/// Wire formats, exactly as documented in the API's OpenAPI spec (`/api-json`).
struct ListResponse<Item: Decodable>: Decodable {
    let count: Int
    let data: [Item]
}

struct VideoDeviceDTO: Codable, Equatable {
    var id: String?
    let name: String
    let serial: String
    let username: String
    let password: String
}

struct AlarmCentralDTO: Codable, Equatable {
    var id: String?
    let name: String
    let macAddress: String
    let password: String
}

/// NestJS error body. `message` is a string for most errors and an array of strings for validation errors.
struct APIErrorDTO: Decodable {
    let statusCode: Int?
    let messages: [String]

    private enum CodingKeys: String, CodingKey { case statusCode, message }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        statusCode = try container.decodeIfPresent(Int.self, forKey: .statusCode)
        if let list = try? container.decode([String].self, forKey: .message) {
            messages = list
        } else if let single = try? container.decode(String.self, forKey: .message) {
            messages = [single]
        } else {
            messages = []
        }
    }
}

// MARK: - Mapping

extension VideoDeviceDTO {
    init(info: VideoInfo, name: String) {
        self.init(id: nil, name: name, serial: info.serial, username: info.username, password: info.password)
    }

    func toDomain() throws -> Device {
        guard let id else { throw DeviceErrorMapper.Invalid.response }
        return Device(id: id, name: name, details: .video(VideoInfo(serial: serial, username: username, password: password)))
    }
}

extension AlarmCentralDTO {
    init(info: AlarmInfo, name: String) {
        self.init(id: nil, name: name, macAddress: info.macAddress, password: info.password)
    }

    func toDomain() throws -> Device {
        guard let id else { throw DeviceErrorMapper.Invalid.response }
        return Device(id: id, name: name, details: .alarm(AlarmInfo(macAddress: macAddress, password: password)))
    }
}
