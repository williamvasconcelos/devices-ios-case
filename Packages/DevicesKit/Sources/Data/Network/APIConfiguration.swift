import Foundation

/// Where the API lives and how to authenticate. Read from Info.plist, which gets the values from
/// `Config/*.xcconfig` at build time, so the token never appears in source control.
public struct APIConfiguration: Sendable, Equatable {
    public let baseURL: URL
    public let token: String

    public init(baseURL: URL, token: String) {
        self.baseURL = baseURL
        self.token = token
    }

    public enum LoadError: Error, Equatable {
        case missingBaseURL
        case missingToken
    }

    /// Builds the configuration from an Info.plist dictionary (`Bundle.main.infoDictionary`).
    public static func load(from info: [String: Any]?) throws(LoadError) -> APIConfiguration {
        guard let rawURL = (info?["APIBaseURL"] as? String)?.trimmingCharacters(in: .whitespaces),
              let url = URL(string: rawURL), url.scheme != nil, url.host != nil else {
            throw .missingBaseURL
        }
        let token = (info?["APIToken"] as? String)?.trimmingCharacters(in: .whitespaces) ?? ""
        // An unexpanded `$(API_TOKEN)` or the example placeholder means Secrets.xcconfig is missing.
        guard !token.isEmpty, !token.hasPrefix("$("), token != "paste-your-token-here" else {
            throw .missingToken
        }
        return APIConfiguration(baseURL: url, token: token)
    }
}
