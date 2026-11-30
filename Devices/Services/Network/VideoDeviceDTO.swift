/// Wire format, exactly as documented in the API's OpenAPI spec (`/api-json`).
struct VideoDeviceDTO: Codable, Equatable {
    var id: String?
    let name: String
    let serial: String
    let username: String
    let password: String
}

extension VideoDeviceDTO {
    init(info: VideoInfo, name: String) {
        self.init(id: nil, name: name, serial: info.serial, username: info.username, password: info.password)
    }

    func toDomain() throws -> Device {
        guard let id else { throw InvalidResponseError.response }
        return Device(id: id, name: name, details: .video(VideoInfo(serial: serial, username: username, password: password)))
    }
}
