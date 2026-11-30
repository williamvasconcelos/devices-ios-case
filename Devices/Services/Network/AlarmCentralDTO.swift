/// Wire format, exactly as documented in the API's OpenAPI spec (`/api-json`).
struct AlarmCentralDTO: Codable, Equatable {
    var id: String?
    let name: String
    let macAddress: String
    let password: String
}

extension AlarmCentralDTO {
    init(info: AlarmInfo, name: String) {
        self.init(id: nil, name: name, macAddress: info.macAddress, password: info.password)
    }

    func toDomain() throws -> Device {
        guard let id else { throw InvalidResponseError.response }
        return Device(id: id, name: name, details: .alarm(AlarmInfo(macAddress: macAddress, password: password)))
    }
}
