/// Display texts (pt-BR) for models, shared by views and ViewModels.
extension DeviceKind {
    var title: String {
        switch self {
        case .video: "Vídeo"
        case .alarm: "Alarme"
        }
    }
}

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

extension Device {
    /// Second line of the card: serial for cameras, formatted MAC for alarms.
    var subtitle: String {
        switch details {
        case let .video(info): info.serial
        case let .alarm(info): MACAddress.formatted(info.macAddress)
        }
    }
}

func pluralDevices(_ count: Int) -> String {
    count == 1 ? "1 dispositivo" : "\(count) dispositivos"
}
