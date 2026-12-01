import Foundation
import os

/// One logger per area, all under the app's subsystem (filter by it in Console.app).
/// Never log the API token or device passwords: only ids, status codes and error descriptions.
extension Logger {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.williamvasconcelos.devices"

    static let app = Logger(subsystem: subsystem, category: "App")
    static let network = Logger(subsystem: subsystem, category: "Network")
    static let persistence = Logger(subsystem: subsystem, category: "Persistence")
    static let sync = Logger(subsystem: subsystem, category: "Sync")
}
