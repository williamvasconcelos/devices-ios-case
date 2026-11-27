import SwiftUI

@main
struct DevicesApp: App {
    @MainActor private static let container: AppContainer = {
        #if DEBUG
            if let container = AppContainer.forUITestsIfRequested() {
                return container
            }
        #endif
        return .live()
    }()

    var body: some Scene {
        WindowGroup {
            DeviceListScreen(container: Self.container)
        }
    }
}
