import Foundation

/// The dashboard chips.
public enum DeviceFilter: String, Hashable, Sendable, CaseIterable {
    case all, favorites, video, alarm

    public func matches(_ device: Device) -> Bool {
        switch self {
        case .all: true
        case .favorites: device.isFavorite
        case .video: device.kind == .video
        case .alarm: device.kind == .alarm
        }
    }
}

public extension [Device] {
    /// Applies a chip and a name search. Search ignores case and accents ("camera" finds "Câmera").
    func filtered(by filter: DeviceFilter, search: String) -> [Device] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        return self.filter { device in
            filter.matches(device)
                && (query.isEmpty || device.name.range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil)
        }
    }
}
