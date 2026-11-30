import Foundation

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
