import DesignSystem
@testable import Devices
import SnapshotTesting
import SwiftUI
import Testing

/// Pixel snapshots of the reusable components, in light, dark and large text.
/// References live in `__Snapshots__/`. To record again after an intended visual change, delete the image
/// (or run with `SNAPSHOT_TESTING_RECORD=all`) and review the new file in the diff.
@MainActor
@Suite(.snapshots(record: .missing))
struct ComponentSnapshotTests {
    // MARK: Device card

    @Test(arguments: SnapshotAppearance.allCases)
    func test_deviceRow_camera(_ appearance: SnapshotAppearance) {
        assertComponentSnapshot(of: row(Fixture.camera), appearance: appearance)
    }

    @Test(arguments: SnapshotAppearance.allCases)
    func test_deviceRow_alarmWithFormattedMAC(_ appearance: SnapshotAppearance) {
        assertComponentSnapshot(of: row(Fixture.alarm), appearance: appearance)
    }

    @Test(arguments: SnapshotAppearance.allCases)
    func test_deviceRow_favorite(_ appearance: SnapshotAppearance) {
        assertComponentSnapshot(of: row(Fixture.favoriteAlarm), appearance: appearance)
    }

    @Test(arguments: SnapshotAppearance.allCases)
    func test_deviceRow_waitingForSync(_ appearance: SnapshotAppearance) {
        var pending = Fixture.camera
        pending.isPendingSync = true
        assertComponentSnapshot(of: row(pending), appearance: appearance)
    }

    @Test(arguments: SnapshotAppearance.allCases)
    func test_deviceRow_longNameWrapsToTwoLines(_ appearance: SnapshotAppearance) {
        let device = Device(
            id: "v9",
            name: "Câmera do estacionamento coberto, entrada lateral do bloco B",
            details: Fixture.camera.details
        )
        assertComponentSnapshot(of: row(device), appearance: appearance)
    }

    // MARK: Actions sheet

    @Test(arguments: SnapshotAppearance.allCases)
    func test_actionsSheet_notFavorite(_ appearance: SnapshotAppearance) {
        assertComponentSnapshot(of: DeviceActionsSheetView(device: Fixture.camera) { _ in }, appearance: appearance)
    }

    @Test(arguments: SnapshotAppearance.allCases)
    func test_actionsSheet_favorite(_ appearance: SnapshotAppearance) {
        assertComponentSnapshot(of: DeviceActionsSheetView(device: Fixture.favoriteAlarm) { _ in }, appearance: appearance)
    }

    // MARK: Empty and error states

    @Test(arguments: SnapshotAppearance.allCases)
    func test_stateView_noDevices(_ appearance: SnapshotAppearance) {
        let view = StateView(
            systemImage: "video.badge.plus",
            title: "Nenhum dispositivo",
            message: "Adicione uma câmera ou central de alarme para começar.",
            actionTitle: "Adicionar dispositivo"
        ) {}
        assertComponentSnapshot(of: view, appearance: appearance)
    }

    @Test(arguments: SnapshotAppearance.allCases)
    func test_stateView_noFavorites(_ appearance: SnapshotAppearance) {
        let view = StateView(
            systemImage: "star",
            title: "Nenhum favorito",
            message: "Use o menu de um dispositivo para marcá-lo como favorito."
        )
        assertComponentSnapshot(of: view, appearance: appearance)
    }

    @Test(arguments: SnapshotAppearance.allCases)
    func test_stateView_error(_ appearance: SnapshotAppearance) {
        let view = StateView(
            systemImage: "wifi.exclamationmark",
            title: "Não foi possível carregar",
            message: "Token de acesso inválido ou expirado.",
            actionTitle: "Tentar novamente"
        ) {}
        assertComponentSnapshot(of: view, appearance: appearance)
    }

    // MARK: Snackbar

    @Test(arguments: SnapshotAppearance.allCases)
    func test_snackbar_success(_ appearance: SnapshotAppearance) {
        assertComponentSnapshot(of: SnackbarView(message: "Dispositivo adicionado", isError: false), appearance: appearance)
    }

    @Test(arguments: SnapshotAppearance.allCases)
    func test_snackbar_error(_ appearance: SnapshotAppearance) {
        let view = SnackbarView(message: "Não foi possível salvar. Sem conexão com a internet.", isError: true)
        assertComponentSnapshot(of: view, appearance: appearance)
    }

    private func row(_ device: Device) -> some View {
        DeviceRowView(device: device, onOpen: {}, onMore: {})
            .padding(.horizontal, Spacing.l)
    }
}
