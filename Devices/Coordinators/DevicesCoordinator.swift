import Foundation

/// Navigation of the devices flow: which screen is pushed, which sheet is open and which removal waits for
/// confirmation. Views report what the user did ("show info", "edit this") and the coordinator decides where
/// that leads, so no screen knows about another.
///
/// The coordinator never touches data. When the user decides on a data action (favorite in the actions sheet, a
/// confirmed removal), it hands the decision to `actionHandler`, the list's ViewModel, which it creates but
/// doesn't own: the list screen owns its ViewModel and starts it.
@MainActor
final class DevicesCoordinator: ObservableObject {
    @Published var path: [DevicesRoute] = []
    @Published var sheet: DevicesSheet?
    /// Waiting for the "Remover dispositivo?" confirmation.
    @Published var deviceToDelete: Device?

    /// Runs the data actions chosen in the flow. Weak: the list screen owns it.
    weak var actionHandler: (any DeviceActionHandling)?

    /// Chosen in the actions sheet, run only after the sheet is fully gone: presenting a sheet, an alert or a push
    /// while another sheet is still closing is ignored by SwiftUI. A plain value, so tests can read it.
    private(set) var actionAfterSheetDismissal: (action: DeviceAction, device: Device)?

    // MARK: - Screens

    /// Creates the list's ViewModel and keeps it as the handler of the flow's data actions.
    func makeListViewModel() -> DeviceListViewModel {
        let viewModel = DeviceListViewModel()
        actionHandler = viewModel
        return viewModel
    }

    // MARK: - Navigation

    func showInfo(deviceID: String) {
        path.append(.info(deviceID: deviceID))
    }

    func showActions(for device: Device) {
        sheet = .actions(device)
    }

    func showCreateForm() {
        sheet = .form(.create)
    }

    func showEditForm(for device: Device) {
        sheet = .form(.edit(device))
    }

    func requestDelete(_ device: Device) {
        deviceToDelete = device
    }

    /// The information screen's device is gone (removed here, or by a sync): leave that screen.
    func deviceWasRemoved(deviceID: String) {
        path.removeAll { $0 == .info(deviceID: deviceID) }
    }

    // MARK: - Actions sheet

    func handle(_ action: DeviceAction, for device: Device) async {
        switch action {
        case .toggleFavorite:
            sheet = nil
            await actionHandler?.toggleFavorite(device)
        case .info, .edit, .delete:
            actionAfterSheetDismissal = (action, device)
            sheet = nil
        }
    }

    /// Called by the view when the sheet finished closing.
    func sheetDidDismiss() {
        guard let (action, device) = actionAfterSheetDismissal else { return }
        actionAfterSheetDismissal = nil
        switch action {
        case .info: showInfo(deviceID: device.id)
        case .edit: showEditForm(for: device)
        case .delete: requestDelete(device)
        case .toggleFavorite: break // runs right away, see `handle`
        }
    }

    // MARK: - Removal

    /// The alert passes the device it showed: its binding may be cleared before the button action runs.
    func confirmDelete(_ device: Device) async {
        deviceToDelete = nil
        await actionHandler?.delete(device)
    }
}
