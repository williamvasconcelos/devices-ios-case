/// MAC address helpers. The API wants 12 hex digits without separators; the prototype shows `A0:B1:C2:D3:E4:F5`.
public enum MACAddress {
    /// Uppercases and strips `:`, `-`, `.` and spaces, so users can type or paste any common format.
    public static func normalize(_ raw: String) -> String {
        raw.uppercased().filter { !":-. ".contains($0) }
    }

    /// True when the normalized value has exactly 12 hex digits.
    public static func isValid(_ raw: String) -> Bool {
        let value = normalize(raw)
        return value.count == 12 && value.allSatisfy(\.isHexDigit)
    }

    /// `A0B1C2D3E4F5` → `A0:B1:C2:D3:E4:F5`. Values that aren't valid MACs come back unchanged.
    public static func formatted(_ raw: String) -> String {
        guard isValid(raw) else { return raw }
        let value = Array(normalize(raw))
        return stride(from: 0, to: value.count, by: 2)
            .map { String(value[$0 ..< $0 + 2]) }
            .joined(separator: ":")
    }
}
