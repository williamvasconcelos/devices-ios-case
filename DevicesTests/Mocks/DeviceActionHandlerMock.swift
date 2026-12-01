@testable import Devices

/// Records the data actions the coordinator hands back, instead of running them.
@MainActor
final class DeviceActionHandlerMock: DeviceActionHandling {
    private(set) var calls: [DeviceActionHandlerCall] = []

    func toggleFavorite(_ device: Device) async {
        calls.append(.toggleFavorite(id: device.id))
    }

    func delete(_ device: Device) async {
        calls.append(.delete(id: device.id))
    }
}
