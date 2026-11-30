@testable import Devices
import Testing

/// Navigation rules, without SwiftUI: each intent must lead to the right screen, and actions chosen in the
/// actions sheet must wait until that sheet is closed.
@MainActor
struct DevicesCoordinatorTests {
    let repository = DeviceRepositoryMock()
    let snackbar = SnackbarServiceMock()

    private func makeSUT() -> DevicesCoordinator {
        withDependencies(.mock(repository: repository, snackbar: snackbar)) {
            DevicesCoordinator()
        }
    }

    @Test func test_init_startsOnTheListWithNothingPresented() {
        let sut = makeSUT()

        #expect(sut.path.isEmpty)
        #expect(sut.sheet == nil)
        #expect(sut.deviceToDelete == nil)
    }

    @Test func test_showInfo_pushesTheInformationScreen() {
        let sut = makeSUT()

        sut.showInfo(deviceID: "v1")

        #expect(sut.path == [.info(deviceID: "v1")])
    }

    @Test func test_showCreateForm_presentsAnEmptyForm() {
        let sut = makeSUT()

        sut.showCreateForm()

        #expect(sut.sheet == .form(.create))
    }

    @Test func test_showEditForm_presentsTheFormFilledWithTheDevice() {
        let sut = makeSUT()

        sut.showEditForm(for: Fixture.camera)

        #expect(sut.sheet == .form(.edit(Fixture.camera)))
    }

    @Test func test_showActions_presentsTheActionsSheet() {
        let sut = makeSUT()

        sut.showActions(for: Fixture.camera)

        #expect(sut.sheet == .actions(Fixture.camera))
    }

    @Test func test_handleInfo_closesTheSheetAndPushesOnlyAfterItIsGone() async {
        let sut = makeSUT()
        sut.showActions(for: Fixture.camera)

        await sut.handle(.info, for: Fixture.camera)
        #expect(sut.sheet == nil)
        #expect(sut.path.isEmpty) // still closing: pushing now would be ignored

        sut.sheetDidDismiss()
        #expect(sut.path == [.info(deviceID: "v1")])
    }

    @Test func test_handleEdit_opensTheFormAfterTheActionsSheetCloses() async {
        let sut = makeSUT()
        sut.showActions(for: Fixture.camera)

        await sut.handle(.edit, for: Fixture.camera)
        sut.sheetDidDismiss()

        #expect(sut.sheet == .form(.edit(Fixture.camera)))
    }

    @Test func test_handleDelete_asksForConfirmationAfterTheActionsSheetCloses() async {
        let sut = makeSUT()
        sut.showActions(for: Fixture.camera)

        await sut.handle(.delete, for: Fixture.camera)
        #expect(sut.deviceToDelete == nil)

        sut.sheetDidDismiss()
        #expect(sut.deviceToDelete == Fixture.camera)
        #expect(repository.calls.isEmpty) // nothing removed before the user confirms
    }

    @Test func test_handleToggleFavorite_closesTheSheetAndMarksTheFavorite() async {
        let sut = makeSUT()
        sut.showActions(for: Fixture.camera)

        await sut.handle(.toggleFavorite, for: Fixture.camera)

        #expect(sut.sheet == nil)
        #expect(repository.calls == [.setFavorite(id: "v1", isFavorite: true)])
        #expect(snackbar.messages == [.success("Adicionado aos favoritos")])
    }

    @Test func test_sheetDidDismiss_withoutAPendingAction_doesNothing() {
        let sut = makeSUT()
        sut.showCreateForm()
        sut.sheet = nil // the form closed itself

        sut.sheetDidDismiss()

        #expect(sut.sheet == nil)
        #expect(sut.path.isEmpty)
    }

    @Test func test_confirmDelete_removesTheDeviceAndClosesTheConfirmation() async {
        let sut = makeSUT()
        sut.requestDelete(Fixture.camera)

        await sut.confirmDelete(Fixture.camera)

        #expect(sut.deviceToDelete == nil)
        #expect(repository.calls == [.delete(id: "v1")])
        #expect(snackbar.messages == [.success("Dispositivo removido")])
    }

    @Test func test_deviceWasRemoved_leavesItsInformationScreen() {
        let sut = makeSUT()
        sut.showInfo(deviceID: "v1")

        sut.deviceWasRemoved(deviceID: "v1")

        #expect(sut.path.isEmpty)
    }
}
