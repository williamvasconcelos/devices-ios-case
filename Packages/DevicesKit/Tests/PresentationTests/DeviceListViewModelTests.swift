import Domain
@testable import Presentation
import Testing

@MainActor
struct DeviceListViewModelTests {
    let snackbar = SnackbarCenter(duration: .seconds(60))

    private func started(_ repository: FakeRepository) -> (DeviceListViewModel, Task<Void, Never>) {
        let viewModel = DeviceListViewModel(repository: repository, snackbar: snackbar)
        return (viewModel, Task { await viewModel.start() })
    }

    @Test func startsLoadingThenShowsDevicesAndSyncs() async throws {
        let repository = FakeRepository(devices: [Fixture.camera, Fixture.alarm])
        let viewModel = DeviceListViewModel(repository: repository, snackbar: snackbar)
        #expect(viewModel.content == .loading)

        let task = Task { await viewModel.start() }
        defer { task.cancel() }
        try await waitUntil { viewModel.content == .devices([Fixture.camera, Fixture.alarm]) }
        try await waitUntil { repository.calls == ["sync", "refresh"] }
        #expect(viewModel.subtitle == "2 dispositivos")
    }

    @Test func reactsToDatabaseChanges() async throws {
        let repository = FakeRepository(devices: [Fixture.camera])
        let (viewModel, task) = started(repository)
        defer { task.cancel() }
        try await waitUntil { viewModel.allDevices.count == 1 }

        repository.emit([Fixture.camera, Fixture.alarm])
        try await waitUntil { viewModel.allDevices.count == 2 }
    }

    @Test func emptyDatabaseAfterSuccessfulSyncIsEmptyState() async throws {
        let (viewModel, task) = started(FakeRepository())
        defer { task.cancel() }
        try await waitUntil { viewModel.content == .empty(.noDevices) }
        #expect(viewModel.subtitle == "0 dispositivos")
    }

    @Test func failedFirstSyncWithNothingStoredShowsErrorStateWithoutSnackbar() async throws {
        let repository = FakeRepository()
        repository.refreshError = .unauthorized
        let (viewModel, task) = started(repository)
        defer { task.cancel() }

        try await waitUntil { viewModel.content == .error("Token de acesso inválido ou expirado.") }
        #expect(snackbar.current == nil)
    }

    @Test func offlineWithCachedDataKeepsListAndShowsSnackbar() async throws {
        let repository = FakeRepository(devices: [Fixture.camera])
        repository.refreshError = .offline
        let (viewModel, task) = started(repository)
        defer { task.cancel() }

        try await waitUntil { snackbar.current != nil }
        #expect(viewModel.content == .devices([Fixture.camera]))
        #expect(snackbar.current?.text == "Sem conexão. Mostrando os últimos dados sincronizados.")
        #expect(snackbar.current?.style == .error)
    }

    @Test func retryAfterErrorRecovers() async throws {
        let repository = FakeRepository()
        repository.refreshError = .offline
        let (viewModel, task) = started(repository)
        defer { task.cancel() }
        try await waitUntil {
            if case .error = viewModel.content {
                true
            } else {
                false
            }
        }

        repository.refreshError = nil
        await viewModel.refresh()
        #expect(viewModel.content == .empty(.noDevices))
    }

    @Test func chipsAndSearchProduceTheRightEmptyStates() async throws {
        let (viewModel, task) = started(FakeRepository(devices: [Fixture.camera]))
        defer { task.cancel() }
        try await waitUntil { viewModel.content == .devices([Fixture.camera]) } // the screen state, not just the data

        viewModel.filter = .favorites
        #expect(viewModel.content == .empty(.noFavorites))
        viewModel.filter = .all
        viewModel.searchText = "inexistente"
        #expect(viewModel.content == .empty(.noResults))
        viewModel.searchText = "garagem"
        #expect(viewModel.content == .devices([Fixture.camera]))
    }

    @Test func singularSubtitle() async throws {
        let (viewModel, task) = started(FakeRepository(devices: [Fixture.camera]))
        defer { task.cancel() }
        try await waitUntil { viewModel.subtitle == "1 dispositivo" }
    }

    @Test func toggleFavoriteFlipsTheFlag() async {
        let repository = FakeRepository()
        let viewModel = DeviceListViewModel(repository: repository, snackbar: snackbar)
        await viewModel.toggleFavorite(Fixture.camera) // not favorite → mark
        await viewModel.toggleFavorite(Fixture.alarm) // favorite → unmark
        #expect(repository.calls == ["favorite v1 true", "favorite a1 false"])
        #expect(snackbar.current?.text == "Removido dos favoritos")
    }

    @Test func deleteReportsSuccessAndFailure() async {
        let repository = FakeRepository()
        let viewModel = DeviceListViewModel(repository: repository, snackbar: snackbar)

        await viewModel.delete(Fixture.camera)
        #expect(snackbar.current?.text == "Dispositivo removido")

        repository.writeError = .offline
        await viewModel.delete(Fixture.camera)
        #expect(snackbar.current?.text == "Não foi possível remover. Sem conexão com a internet.")
        #expect(snackbar.current?.style == .error)
    }
}
