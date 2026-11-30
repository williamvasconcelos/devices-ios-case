#if DEBUG
    import Foundation

    /// In-memory wiring with sample data, for SwiftUI previews and UI tests (`-ui-testing` launch argument).
    @MainActor
    extension DependencyContainer {
        static func preview(devices: [Device] = SampleData.devices, remoteError: DeviceError? = nil) -> DependencyContainer {
            // swiftlint:disable:next force_try
            let localStore = try! DeviceLocalStore(storeType: .inMemory)
            let snackbar = SnackbarService()
            return DependencyContainer(
                deviceRepository: DeviceRepository(
                    service: SampleDeviceService(devices: devices, error: remoteError),
                    localStore: localStore
                ),
                networkMonitor: FixedNetworkMonitor(isOnline: remoteError != .offline),
                snackbar: snackbar,
                snackbarPresenter: snackbar
            )
        }

        /// `-ui-testing` → sample data; add `-ui-testing-empty` or `-ui-testing-offline` for other states.
        static func forUITestsIfRequested() -> DependencyContainer? {
            let arguments = ProcessInfo.processInfo.arguments
            guard arguments.contains("-ui-testing") else { return nil }
            if arguments.contains("-ui-testing-empty") {
                return .preview(devices: [])
            }
            if arguments.contains("-ui-testing-offline") {
                return .preview(devices: [], remoteError: .offline)
            }
            return .preview()
        }
    }

#endif
