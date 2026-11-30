/// One label/value line of the information screen.
struct DeviceInfoRow: Equatable, Identifiable {
    var id: String {
        label
    }

    let label: String
    let value: String
    let isCopyable: Bool
}
