/// Chip titles (pt-BR).
extension DeviceFilter {
    var title: String {
        switch self {
        case .all: "Todos"
        case .favorites: "Favoritos"
        case .video: "Câmeras"
        case .alarm: "Alarmes"
        }
    }
}
