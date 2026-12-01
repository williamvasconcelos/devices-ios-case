import Foundation

extension ProcessInfo {
    /// Unit tests run inside the app process (hosted tests), and XCTest sets this variable for them. UI tests launch
    /// the app as a separate process without it.
    var isRunningUnitTests: Bool {
        environment["XCTestConfigurationFilePath"] != nil
    }
}
