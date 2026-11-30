/// Fields of an alarm central.
struct AlarmInfo: Hashable, Sendable {
    /// Stored without separators, as the API expects (e.g. `A0B1C2D3E4F5`).
    var macAddress: String
    var password: String
}
