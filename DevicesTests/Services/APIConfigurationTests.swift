@testable import Devices
import Foundation
import Testing

struct APIConfigurationTests {
    private let url = "http://example.com:8080"

    @Test func test_loadsURLAndToken() throws {
        let config = try APIConfiguration.load(from: ["APIBaseURL": url, "APIToken": "abc"])
        #expect(config.baseURL.absoluteString == url)
        #expect(config.token == "abc")
    }

    @Test(arguments: ["", "   ", "$(API_TOKEN)", "paste-your-token-here"])
    func test_rejectsMissingOrPlaceholderToken(token: String) {
        #expect(throws: APIConfiguration.LoadError.missingToken) {
            try APIConfiguration.load(from: ["APIBaseURL": url, "APIToken": token])
        }
    }

    @Test func test_rejectsMissingToken() {
        #expect(throws: APIConfiguration.LoadError.missingToken) {
            try APIConfiguration.load(from: ["APIBaseURL": url])
        }
    }

    @Test(arguments: [nil, "", "not a url", "squadapps.com"] as [String?])
    func test_rejectsInvalidBaseURL(value: String?) {
        var info: [String: Any] = ["APIToken": "abc"]
        info["APIBaseURL"] = value
        #expect(throws: APIConfiguration.LoadError.missingBaseURL) {
            try APIConfiguration.load(from: info)
        }
    }
}
