/// Whether the form creates a device or edits an existing one (fields come prefilled).
enum DeviceFormMode: Equatable {
    case create
    case edit(Device)
}
