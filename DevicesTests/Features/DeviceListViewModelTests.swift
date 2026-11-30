@testable import Devices
import Testing

/// Every test is deterministic: the mocks are configured before the action, `start()` ends because the mock
/// streams end, and the assertions read the final state. No sleeps, no polling.
@MainActor
struct DeviceListViewModelTests {
    let repository = DeviceRepositoryMock()
    let snackbar = SnackbarServiceMock()

    private func makeSUT(network: NetworkMonitorMock = NetworkMonitorMock(true)) -> DeviceListViewModel {
        withDependencies(.mock(repository: repository, network: network, snackbar: snackbar)) {
            DeviceListViewModel()
        }
    }

    @Test func test_init_beforeStart_isLoading() {
        let sut = makeSUT()

        #expect(sut.content == .loading)
    }

    @Test func test_start_withStoredDevices_showsThemAndSyncsOutboxBeforeFetching() async {
        repository.emissions = [[Fixture.camera, Fixture.alarm]]
        let sut = makeSUT()

        await sut.start()

        #expect(sut.content == .devices([Fixture.camera, Fixture.alarm]))
        #expect(sut.subtitle == "2 dispositivos")
        #expect(repository.calls == [.syncPendingChanges, .refresh])
    }

    @Test func test_start_whenDatabaseChanges_showsTheLatestData() async {
        repository.emissions = [[Fixture.camera], [Fixture.camera, Fixture.alarm]]
        let sut = makeSUT()

        await sut.start()

        #expect(sut.allDevices == [Fixture.camera, Fixture.alarm])
    }

    @Test func test_start_withEmptyDatabaseAndSuccessfulSync_showsEmptyState() async {
        let sut = makeSUT()

        await sut.start()

        #expect(sut.content == .empty(.noDevices))
        #expect(sut.subtitle == "0 dispositivos")
    }

    @Test func test_start_withOneDevice_usesSingularSubtitle() async {
        repository.emissions = [[Fixture.camera]]
        let sut = makeSUT()

        await sut.start()

        #expect(sut.subtitle == "1 dispositivo")
    }

    @Test func test_start_whenFirstSyncFailsWithNothingStored_showsErrorStateWithoutSnackbar() async {
        repository.refreshResult = .failure(.unauthorized)
        let sut = makeSUT()

        await sut.start()

        #expect(sut.content == .error("Token de acesso inválido ou expirado."))
        #expect(snackbar.messages.isEmpty)
    }

    @Test func test_start_offlineWithCachedData_keepsListAndShowsSnackbar() async {
        repository.emissions = [[Fixture.camera]]
        repository.refreshResult = .failure(.offline)
        let sut = makeSUT()

        await sut.start()

        #expect(sut.content == .devices([Fixture.camera]))
        #expect(snackbar.messages == [.error("Sem conexão. Mostrando os últimos dados sincronizados.")])
    }

    @Test func test_refresh_afterError_recovers() async {
        repository.refreshResult = .failure(.offline)
        let sut = makeSUT()
        await sut.start()

        repository.refreshResult = .success(SyncReport())
        await sut.refresh()

        #expect(sut.content == .empty(.noDevices))
    }

    @Test func test_filterAndSearch_withoutMatches_explainWhyTheListIsEmpty() async {
        repository.emissions = [[Fixture.camera]]
        let sut = makeSUT()
        await sut.start()

        sut.filter = .favorites
        #expect(sut.content == .empty(.noFavorites))

        sut.filter = .all
        sut.searchText = "inexistente"
        #expect(sut.content == .empty(.noResults))

        sut.searchText = "garagem"
        #expect(sut.content == .devices([Fixture.camera]))
    }

    @Test func test_toggleFavorite_flipsTheFlagLocally() async {
        let sut = makeSUT()

        await sut.toggleFavorite(Fixture.camera)
        await sut.toggleFavorite(Fixture.favoriteAlarm)

        #expect(repository.calls == [
            .setFavorite(id: "v1", isFavorite: true),
            .setFavorite(id: "a1", isFavorite: false)
        ])
        #expect(snackbar.messages == [.success("Adicionado aos favoritos"), .success("Removido dos favoritos")])
    }

    @Test func test_delete_whenSynced_reportsSuccess() async {
        let sut = makeSUT()

        await sut.delete(Fixture.camera)

        #expect(repository.calls == [.delete(id: "v1")])
        #expect(snackbar.last == .success("Dispositivo removido"))
    }

    @Test func test_delete_whenItFails_reportsTheReason() async {
        repository.deleteResult = .failure(.offline)
        let sut = makeSUT()

        await sut.delete(Fixture.camera)

        #expect(snackbar.last == .error("Não foi possível remover. Sem conexão com a internet."))
    }
}
