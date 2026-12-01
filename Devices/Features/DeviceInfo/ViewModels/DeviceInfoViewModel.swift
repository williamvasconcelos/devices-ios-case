import Foundation

/// Information screen: follows one device in the database, so edits and favorite changes show up live.
@MainActor
final class DeviceInfoViewModel: ObservableObject {
    @Published private(set) var device: Device?
    /// Becomes true when the device doesn't exist: removed by the user or by a sync while the screen is open, or
    /// already gone when it opened. The screen then closes instead of loading forever.
    @Published private(set) var wasRemoved = false

    let deviceID: String
    @Injected(\.deviceRepository) private var repository
    @Injected(\.snackbar) private var snackbar

    init(deviceID: String) {
        self.deviceID = deviceID
    }

    var rows: [DeviceInfoRow] {
        guard let device else { return [] }
        let type = DeviceInfoRow(label: "Tipo", value: device.kind.title, isCopyable: false)
        var rows: [DeviceInfoRow] = switch device.details {
        case let .video(info):
            [
                type,
                DeviceInfoRow(label: "Número de série", value: info.serial, isCopyable: true),
                DeviceInfoRow(label: "Usuário", value: info.username, isCopyable: true)
            ]
        case let .alarm(info):
            [type, DeviceInfoRow(label: "MAC Address", value: MACAddress.formatted(info.macAddress), isCopyable: true)]
        }
        if device.isPendingSync {
            // Offline, or online with the queue held back by a server error: either way, not sent yet.
            rows.append(DeviceInfoRow(label: "Sincronização", value: "Aguardando sincronização", isCopyable: false))
        }
        return rows
    }

    func start() async {
        // `nil` means the device doesn't exist (the repository already follows a device whose temporary id was
        // replaced by the server's), whether it was there before or not.
        for await device in repository.deviceStream(id: deviceID) {
            self.device = device
            if device == nil {
                wasRemoved = true
            }
        }
    }

    func toggleFavorite() async {
        guard let device else { return }
        do {
            try await repository.setFavorite(!device.isFavorite, deviceID: device.id)
            snackbar.success(device.favoriteToggleMessage)
        } catch {
            snackbar.error(DeviceError(error).message)
        }
    }

    func didCopy(_ row: DeviceInfoRow) {
        snackbar.success("\(row.label) copiado")
    }
}
