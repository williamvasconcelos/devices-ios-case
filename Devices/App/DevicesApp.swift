import SwiftUI

@main
struct DevicesApp: App {
    /// Unit tests run inside the app process. They bring their own mocks, so the real app (database, API)
    /// isn't started.
    private let isRunningUnitTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil

    init() {
        #if DEBUG
            if let container = DependencyContainer.forUITestsIfRequested() {
                DependencyContainer.shared = container
            }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            if isRunningUnitTests {
                Color.clear
            } else {
                DevicesCoordinatorView()
            }
        }
    }
}
