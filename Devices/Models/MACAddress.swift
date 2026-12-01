/// MAC address helpers. The API wants 12 hex digits without separators; the prototype shows `A0:B1:C2:D3:E4:F5`.
enum MACAddress {
    /// Uppercases and strips `:`, `-`, `.` and spaces, so users can type or paste any common format.
    static func normalize(_ raw: String) -> String {
        raw.uppercased().filter { !":-. ".contains($0) }
    }

    /// True when the normalized value has exactly 12 ASCII hex digits. (`Character.isHexDigit` alone also accepts
    /// full-width digits, such as "０", which the API rejects.)
    static func isValid(_ raw: String) -> Bool {
        let value = normalize(raw)
        return value.count == 12 && value.allSatisfy { $0.isASCII && $0.isHexDigit }
    }

    /// `A0B1C2D3E4F5` → `A0:B1:C2:D3:E4:F5`. Values that aren't valid MACs come back unchanged.
    static func formatted(_ raw: String) -> String {
        guard isValid(raw) else { return raw }
        let value = Array(normalize(raw))
        return stride(from: 0, to: value.count, by: 2)
            .map { String(value[$0 ..< $0 + 2]) }
            .joined(separator: ":")
    }
}
