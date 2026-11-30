import Foundation

/// Navigation of the devices flow: which screen is pushed, which sheet is open and which removal waits for
/// confirmation. Views report what the user did ("show info", "edit this") and the coordinator decides where
/// that leads, so no screen knows about another. ViewModels know nothing about navigation.
@MainActor
final class DevicesCoordinator: ObservableObject {
    /// Screens pushed on the navigation stack.
    enum Route: Hashable {
        case info(deviceID: String)
    }

    /// Modal screens.
    enum Sheet: Identifiable, Equatable {
        case actions(Device)
        case form(DeviceFormViewModel.Mode)

        var id: String {
            switch self {
            case let .actions(device): "actions-\(device.id)"
            case .form(.create): "form-create"
            case let .form(.edit(device)): "form-edit-\(device.id)"
            }
        }
    }

    @Published var path: [Route] = []
    @Published var sheet: Sheet?
    /// Waiting for the "Remover dispositivo?" confirmation.
    @Published var deviceToDelete: Device?

    /// The root screen's ViewModel. The coordinator owns it so it can run the actions the flow triggers
    /// (favorite from the actions sheet, confirmed removal from any screen).
    let listViewModel: DeviceListViewModel

    /// Navigation chosen in the actions sheet, run only after the sheet is fully gone: presenting a sheet, an
    /// alert or a push while another sheet is still closing is ignored by SwiftUI.
    private var afterSheetDismissal: (() -> Void)?

    init(listViewModel: DeviceListViewModel? = nil) {
        self.listViewModel = listViewModel ?? DeviceListViewModel()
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

    func handle(_ action: DeviceActionsSheetView.Action, for device: Device) async {
        switch action {
        case .toggleFavorite:
            sheet = nil
            await listViewModel.toggleFavorite(device)
        case .info:
            closeSheet { self.showInfo(deviceID: device.id) }
        case .edit:
            closeSheet { self.showEditForm(for: device) }
        case .delete:
            closeSheet { self.requestDelete(device) }
        }
    }

    /// Called by the view when the sheet finished closing.
    func sheetDidDismiss() {
        let next = afterSheetDismissal
        afterSheetDismissal = nil
        next?()
    }

    // MARK: - Removal

    /// The alert passes the device it showed: its binding may be cleared before the button action runs.
    func confirmDelete(_ device: Device) async {
        deviceToDelete = nil
        await listViewModel.delete(device)
    }

    private func closeSheet(then next: @escaping () -> Void) {
        afterSheetDismissal = next
        sheet = nil
    }
}
