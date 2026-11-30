/// Modal screens.
enum DevicesSheet: Identifiable, Equatable {
    case actions(Device)
    case form(DeviceFormMode)

    var id: String {
        switch self {
        case let .actions(device): "actions-\(device.id)"
        case .form(.create): "form-create"
        case let .form(.edit(device)): "form-edit-\(device.id)"
        }
    }
}
