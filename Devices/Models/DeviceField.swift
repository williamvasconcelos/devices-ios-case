/// Input fields of the add/edit form, used as keys for validation errors.
enum DeviceField: String, Hashable, Sendable, CaseIterable {
    case name, serial, username, password, macAddress
}
