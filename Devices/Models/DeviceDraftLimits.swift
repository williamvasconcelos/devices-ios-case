/// Length limits enforced by the server but missing from the OpenAPI spec (found with the live contract tests).
enum DeviceDraftLimits {
    static let text = 200
    static let serial = 13
}
