@testable import Devices
import Testing

/// Navigation rules, without SwiftUI: each intent must lead to the right screen, actions chosen in the actions
/// sheet must wait until that sheet is closed, and data actions are handed back, never run by the coordinator.
@MainActor
struct DevicesCoordinatorTests {
    /// Kept here because the coordinator only holds it weakly (the list screen owns the real one).
    let handler = DeviceActionHandlerMock()

    private func makeSUT() -> DevicesCoordinator {
        let sut = DevicesCoordinator()
        sut.actionHandler = handler
        return sut
    }

    @Test func test_init_startsOnTheListWithNothingPresented() {
        let sut = makeSUT()

        #expect(sut.path.isEmpty)
        #expect(sut.sheet == nil)
        #expect(sut.deviceToDelete == nil)
    }

    @Test func test_makeListViewModel_becomesTheHandlerOfDataActions() {
        let sut = DevicesCoordinator()

        let viewModel = withDependencies(.mock()) { sut.makeListViewModel() }

        #expect(sut.actionHandler === viewModel)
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
        #expect(sut.actionAfterSheetDismissal?.action == .info)

        sut.sheetDidDismiss()
        #expect(sut.path == [.info(deviceID: "v1")])
        #expect(sut.actionAfterSheetDismissal == nil)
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
        #expect(handler.calls.isEmpty) // nothing removed before the user confirms
    }

    @Test func test_handleToggleFavorite_closesTheSheetAndHandsTheActionBack() async {
        let sut = makeSUT()
        sut.showActions(for: Fixture.camera)

        await sut.handle(.toggleFavorite, for: Fixture.camera)

        #expect(sut.sheet == nil)
        #expect(handler.calls == [.toggleFavorite(id: "v1")])
    }

    @Test func test_sheetDidDismiss_withoutAPendingAction_doesNothing() {
        let sut = makeSUT()
        sut.showCreateForm()
        sut.sheet = nil // the form closed itself

        sut.sheetDidDismiss()

        #expect(sut.sheet == nil)
        #expect(sut.path.isEmpty)
    }

    @Test func test_confirmDelete_closesTheConfirmationAndHandsTheRemovalBack() async {
        let sut = makeSUT()
        sut.requestDelete(Fixture.camera)

        await sut.confirmDelete(Fixture.camera)

        #expect(sut.deviceToDelete == nil)
        #expect(handler.calls == [.delete(id: "v1")])
    }

    @Test func test_confirmDelete_afterTheListIsGone_doesNothing() async {
        let sut = DevicesCoordinator() // no handler: the list screen and its ViewModel no longer exist

        await sut.confirmDelete(Fixture.camera)

        #expect(sut.deviceToDelete == nil)
    }

    @Test func test_deviceWasRemoved_leavesItsInformationScreen() {
        let sut = makeSUT()
        sut.showInfo(deviceID: "v1")

        sut.deviceWasRemoved(deviceID: "v1")

        #expect(sut.path.isEmpty)
    }
}
