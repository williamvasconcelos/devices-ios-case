import Foundation

/// Information screen: follows one device in the database, so edits and favorite changes show up live.
@MainActor
final class DeviceInfoViewModel: ObservableObject {
    @Published private(set) var device: Device?
    /// Becomes true if the device disappears (removed by the user or by a sync), so the screen can close.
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
            rows.append(DeviceInfoRow(label: "Sincronização", value: "Aguardando conexão", isCopyable: false))
        }
        return rows
    }

    func start() async {
        for await device in repository.deviceStream(id: deviceID) {
            if device == nil, self.device != nil {
                wasRemoved = true
            }
            self.device = device
        }
    }

    func toggleFavorite() async {
        guard let device else { return }
        do {
            try await repository.setFavorite(!device.isFavorite, deviceID: device.id)
        } catch {
            snackbar.error(deviceError(error).message)
        }
    }

    func didCopy(_ row: DeviceInfoRow) {
        snackbar.success("\(row.label) copiado")
    }
}
