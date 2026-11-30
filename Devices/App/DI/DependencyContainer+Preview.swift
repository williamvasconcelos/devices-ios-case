#if DEBUG
    import Foundation
    import SwiftUI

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

    /// Runs a SwiftUI preview with its own container (the ViewModels resolve `@Injected` from it).
    struct PreviewWithDependencies<Content: View>: View {
        private let content: () -> Content

        init(_ container: DependencyContainer, @ViewBuilder content: @escaping () -> Content) {
            DependencyContainer.shared = container
            self.content = content
        }

        var body: some View {
            content()
        }
    }

    /// Connectivity that never changes, for previews and UI tests.
    struct FixedNetworkMonitor: NetworkMonitorProtocol {
        let isOnline: Bool

        func updates() -> AsyncStream<Bool> {
            AsyncStream { $0.yield(isOnline) }
        }
    }

    enum SampleData {
        static let devices = [
            Device(
                id: "a1",
                name: "Central de alarme",
                details: .alarm(AlarmInfo(macAddress: "A0B1C2D3E4F5", password: "123456"))
            ),
            Device(
                id: "v1",
                name: "Câmera 1",
                details: .video(VideoInfo(serial: "ABCDE12345678", username: "admin", password: "1234"))
            ),
            Device(
                id: "v2",
                name: "Câmera 2",
                details: .video(VideoInfo(serial: "ABCDE12345679", username: "admin", password: "abcd"))
            )
        ]
    }

    /// A server that lives in memory: behaves like the API (ids, 404) without a network.
    actor SampleDeviceService: DeviceServiceProtocol {
        private var devices: [String: Device]
        private let error: DeviceError?

        init(devices: [Device], error: DeviceError?) {
            self.devices = Dictionary(uniqueKeysWithValues: devices.map { ($0.id, $0) })
            self.error = error
        }

        func fetchDevices(kind: DeviceKind) async throws -> [Device] {
            try await simulateLatency()
            return devices.values.filter { $0.kind == kind }
        }

        func create(_ draft: DeviceDraft) async throws -> Device {
            try await simulateLatency()
            let device = Device(id: UUID().uuidString, name: draft.name, details: draft.details)
            devices[device.id] = device
            return device
        }

        func update(id: String, with draft: DeviceDraft) async throws -> Device {
            try await simulateLatency()
            guard devices[id] != nil else { throw DeviceError.notFound }
            let device = Device(id: id, name: draft.name, details: draft.details)
            devices[id] = device
            return device
        }

        func delete(id: String, kind _: DeviceKind) async throws {
            try await simulateLatency()
            guard devices.removeValue(forKey: id) != nil else { throw DeviceError.notFound }
        }

        private func simulateLatency() async throws {
            try await Task.sleep(for: .milliseconds(300))
            if let error {
                throw error
            }
        }
    }
#endif
