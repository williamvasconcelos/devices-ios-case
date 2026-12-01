import DesignSystem
import SwiftUI

/// Hosts the devices flow: the navigation stack, the sheets and the removal confirmation, all driven by
/// `DevicesCoordinator`. Screens get the coordinator from the environment and only report user intents.
struct DevicesCoordinatorView: View {
    @StateObject private var coordinator = DevicesCoordinator()
    @Injected(\.snackbarPresenter) private var snackbar

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            // Built once: the list screen owns its ViewModel; the coordinator only keeps it as action handler.
            DeviceListView(viewModel: coordinator.makeListViewModel())
                .navigationDestination(for: DevicesRoute.self, destination: destination)
        }
        .tint(Palette.primaryText)
        .sheet(item: $coordinator.sheet, onDismiss: coordinator.sheetDidDismiss, content: sheetContent)
        .deleteConfirmation(for: $coordinator.deviceToDelete) { device in
            Task { await coordinator.confirmDelete(device) }
        }
        // One host for the whole stack (pushed screens included). On the list it sits above the "Adicionar" button.
        .snackbarHost(snackbar, bottomPadding: coordinator.path.isEmpty ? DeviceListLayout.snackbarClearance : Spacing.s)
        .environmentObject(coordinator)
    }

    @ViewBuilder
    private func destination(_ route: DevicesRoute) -> some View {
        switch route {
        case let .info(deviceID):
            DeviceInfoView(deviceID: deviceID)
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: DevicesSheet) -> some View {
        switch sheet {
        case let .actions(device):
            DeviceActionsSheetView(device: device) { action in
                Task { await coordinator.handle(action, for: device) }
            }
            .selfSizingSheet()
        case let .form(mode):
            DeviceFormView(mode: mode)
        }
    }
}

#if DEBUG
    #Preview("Fluxo") { PreviewWithDependencies(.preview()) { DevicesCoordinatorView() } }
#endif
