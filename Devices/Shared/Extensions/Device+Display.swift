/// Display texts (pt-BR) for models, shared by views and ViewModels.
extension DeviceKind {
    /// The one name of each kind across the app: form picker, "Tipo" in Informações, VoiceOver. As in the
    /// prototype's "Alarme | Vídeo" picker. (The filter chips say "Câmeras" and "Alarmes", as the case asks.)
    var title: String {
        switch self {
        case .video: "Vídeo"
        case .alarm: "Alarme"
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

    /// Snackbar text after the user toggles this device's favorite (`self` is the device before the toggle).
    var favoriteToggleMessage: String {
        isFavorite ? "Removido dos favoritos" : "Adicionado aos favoritos"
    }
}

extension [Device] {
    /// "1 dispositivo", "3 dispositivos".
    var countText: String {
        count == 1 ? "1 dispositivo" : "\(count) dispositivos"
    }
}
