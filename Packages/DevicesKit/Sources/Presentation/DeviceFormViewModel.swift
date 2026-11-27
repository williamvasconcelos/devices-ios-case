import Domain
import Foundation

/// Add/Edit form. Validates with the domain rules, shows errors per field and saves through the repository.
@MainActor
public final class DeviceFormViewModel: ObservableObject {
    public enum Mode: Equatable {
        case create
        case edit(Device)
    }

    @Published public var kind: DeviceKind {
        didSet { revalidateIfNeeded() }
    }

    @Published public var name: String {
        didSet { revalidateIfNeeded() }
    }

    @Published public var serial: String {
        didSet { revalidateIfNeeded() }
    }

    @Published public var username: String {
        didSet { revalidateIfNeeded() }
    }

    @Published public var password: String {
        didSet { revalidateIfNeeded() }
    }

    @Published public var macAddress: String {
        didSet { revalidateIfNeeded() }
    }

    @Published public private(set) var errors: [DeviceField: String] = [:]
    @Published public private(set) var isSaving = false

    public let mode: Mode
    private let repository: DeviceRepository
    private let snackbar: SnackbarCenter
    /// Errors appear after the first save attempt, then update live as the user types.
    private var hasAttemptedSave = false

    public init(mode: Mode, repository: DeviceRepository, snackbar: SnackbarCenter) {
        self.mode = mode
        self.repository = repository
        self.snackbar = snackbar
        kind = .video
        name = ""
        serial = ""
        username = ""
        password = ""
        macAddress = ""
        if case let .edit(device) = mode {
            kind = device.kind
            name = device.name
            switch device.details {
            case let .video(info):
                serial = info.serial
                username = info.username
                password = info.password
            case let .alarm(info):
                macAddress = MACAddress.formatted(info.macAddress)
                password = info.password
            }
        }
    }

    public var title: String {
        if case .create = mode {
            return "Novo dispositivo"
        }
        return "Editar dispositivo"
    }

    /// The kind is chosen on creation only; the API has no way to change it.
    public var canChangeKind: Bool {
        mode == .create
    }

    /// Fields shown for the current kind, in screen order.
    public var fields: [DeviceField] {
        switch kind {
        case .video: [.name, .serial, .username, .password]
        case .alarm: [.name, .macAddress, .password]
        }
    }

    public var draft: DeviceDraft {
        let details: Device.Details = switch kind {
        case .video: .video(VideoInfo(serial: serial, username: username, password: password))
        case .alarm: .alarm(AlarmInfo(macAddress: macAddress, password: password))
        }
        return DeviceDraft(name: name, details: details)
    }

    /// Returns `true` when saved, so the view can close.
    public func save() async -> Bool {
        guard !isSaving else { return false }
        hasAttemptedSave = true
        let issues = draft.validate()
        errors = issues.mapValues(\.message)
        guard issues.isEmpty else { return false }

        isSaving = true
        defer { isSaving = false }
        do {
            switch mode {
            case .create:
                let created = try await repository.create(draft)
                snackbar.success(created.isPendingSync
                    ? "Sem conexão. O dispositivo será enviado quando a conexão voltar."
                    : "Dispositivo adicionado")
            case let .edit(device):
                let updated = try await repository.update(id: device.id, with: draft)
                snackbar.success(updated.isPendingSync
                    ? "Sem conexão. A alteração será enviada quando a conexão voltar."
                    : "Dispositivo atualizado")
            }
            return true
        } catch {
            handle(deviceError(error))
            return false
        }
    }

    private func handle(_ error: DeviceError) {
        if error == .conflict {
            switch kind {
            case .video: errors[.serial] = "Já existe uma câmera com este número de série"
            case .alarm: errors[.macAddress] = "Já existe uma central com este MAC address"
            }
        }
        snackbar.error("Não foi possível salvar. \(error.message)")
    }

    private func revalidateIfNeeded() {
        guard hasAttemptedSave else { return }
        let visible = Set(fields)
        errors = draft.validate().filter { visible.contains($0.key) }.mapValues(\.message)
    }
}
