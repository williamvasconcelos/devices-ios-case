/// Data actions the devices flow hands back after the user decides: "Marcar favorito" in the actions sheet and
/// "Remover" in the confirmation. The coordinator only knows that the user chose them; whoever conforms
/// (the list's ViewModel) runs them.
@MainActor
protocol DeviceActionHandling: AnyObject {
    func toggleFavorite(_ device: Device) async
    func delete(_ device: Device) async
}
