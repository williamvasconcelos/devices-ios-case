/// Why `APIConfiguration` couldn't be read from Info.plist.
enum APIConfigurationError: Error, Equatable {
    case missingBaseURL
    case missingToken
}
