/// Why a field value can't be sent.
enum ValidationIssue: Hashable, Sendable {
    case required
    case invalidMACAddress
    case invalidAlarmPassword
    case tooLong(max: Int)
}
