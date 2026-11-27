import Domain
import Foundation

/// Information screen: follows one device in the database, so edits and favorite changes show up live.
@MainActor
public final class DeviceInfoViewModel: ObservableObject {
    public struct Row: Equatable, Identifiable {
        public var id: String {
            label
        }

        public let label: String
        public let value: String
        public let isCopyable: Bool
    }

    @Published public private(set) var device: Device?
    /// Becomes true if the device disappears (removed here or by a sync), so the screen can close.
    @Published public private(set) var wasRemoved = false

    public let deviceID: String
    private let repository: DeviceRepository
    private let snackbar: SnackbarCenter

    public init(deviceID: String, repository: DeviceRepository, snackbar: SnackbarCenter) {
        self.deviceID = deviceID
        self.repository = repository
        self.snackbar = snackbar
    }

    public var rows: [Row] {
        guard let device else { return [] }
        let type = Row(label: "Tipo", value: device.kind.title, isCopyable: false)
        var rows: [Row] = switch device.details {
        case let .video(info):
            [
                type,
                Row(label: "Número de série", value: info.serial, isCopyable: true),
                Row(label: "Usuário", value: info.username, isCopyable: true)
            ]
        case let .alarm(info):
            [type, Row(label: "MAC Address", value: MACAddress.formatted(info.macAddress), isCopyable: true)]
        }
        if device.isPendingSync {
            rows.append(Row(label: "Sincronização", value: "Aguardando conexão", isCopyable: false))
        }
        return rows
    }

    public func start() async {
        for await device in repository.deviceStream(id: deviceID) {
            if device == nil, self.device != nil {
                wasRemoved = true
            }
            self.device = device
        }
    }

    public func toggleFavorite() async {
        guard let device else { return }
        do {
            try await repository.setFavorite(!device.isFavorite, deviceID: device.id)
        } catch {
            snackbar.error(deviceError(error).message)
        }
    }

    /// On success the database stream reports the removal, which sets `wasRemoved` and closes the screen.
    public func delete() async {
        guard let device else { return }
        do {
            let result = try await repository.delete(device)
            snackbar
                .success(result == .queued ? "Removido. A remoção será enviada quando a conexão voltar." : "Dispositivo removido")
        } catch {
            snackbar.error("Não foi possível remover. \(deviceError(error).message)")
        }
    }

    public func didCopy(_ row: Row) {
        snackbar.success("\(row.label) copiado")
    }
}
