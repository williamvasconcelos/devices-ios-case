import Domain
@testable import Presentation
import Testing

@MainActor
struct OfflineViewModelTests {
    let snackbar = SnackbarCenter(duration: .seconds(60))

    @Test func reconnectSendsQueuedChangesAndSaysSo() async throws {
        let repository = FakeRepository(devices: [Fixture.camera])
        let network = FakeNetwork(online: false)
        let viewModel = DeviceListViewModel(repository: repository, snackbar: snackbar, network: network)
        let task = Task { await viewModel.start() }
        defer { task.cancel() }
        try await waitUntil { !viewModel.isOnline }
        try await waitUntil { repository.calls == ["sync", "refresh"] } // first refresh on launch

        repository.syncReport = SyncReport(syncedCount: 2)
        network.set(online: true)

        try await waitUntil { viewModel.isOnline && repository.calls.count == 4 }
        try await waitUntil { snackbar.current?.text == "2 alterações feitas offline foram sincronizadas" }
    }

    @Test func rejectedOfflineChangesAreExplained() async {
        let repository = FakeRepository(devices: [Fixture.camera])
        repository.syncReport = SyncReport(rejected: ["Garagem"])
        let viewModel = DeviceListViewModel(repository: repository, snackbar: snackbar)
        await viewModel.refresh()
        #expect(snackbar.current?.text == "O servidor recusou alterações feitas offline: Garagem. Elas foram descartadas.")
        #expect(snackbar.current?.style == .error)
    }

    @Test func pendingCountComesFromTheDatabase() async throws {
        let repository = FakeRepository(devices: [Fixture.camera])
        repository.pendingCount = 1 // e.g. a queued delete: no row on screen, still counted
        let viewModel = DeviceListViewModel(repository: repository, snackbar: snackbar)
        let task = Task { await viewModel.start() }
        defer { task.cancel() }
        try await waitUntil { viewModel.pendingCount == 1 }
        #expect(viewModel.offlineBannerText == "Sem conexão. 1 alteração aguardando envio.")
    }

    @Test func offlineWithNothingStoredInvitesToAddAnyway() async throws {
        let repository = FakeRepository()
        repository.refreshError = .offline
        let viewModel = DeviceListViewModel(repository: repository, snackbar: snackbar)
        let task = Task { await viewModel.start() }
        defer { task.cancel() }
        try await waitUntil {
            viewModel
                .content == .error("Conecte-se para carregar seus dispositivos, ou adicione um agora: ele será enviado depois.")
        }
    }

    @Test func refusedChangesAreAnnouncedEvenWhenTheFetchFails() async {
        let repository = FakeRepository(devices: [Fixture.camera])
        repository.syncReport = SyncReport(rejected: ["Garagem"])
        repository.refreshError = .timeout
        await DeviceListViewModel(repository: repository, snackbar: snackbar).refresh()
        #expect(snackbar.current?.text == "O servidor recusou alterações feitas offline: Garagem. Elas foram descartadas.")
    }

    @Test func refreshAskedDuringAnotherRefreshRunsAfterIt() async {
        let repository = FakeRepository()
        let viewModel = DeviceListViewModel(repository: repository, snackbar: snackbar)
        async let first: Void = viewModel.refresh()
        async let second: Void = viewModel.refresh() // e.g. reconnect while pulling to refresh
        _ = await (first, second)
        #expect(repository.calls == ["sync", "refresh", "sync", "refresh"])
    }

    @Test func queuedDeleteSaysItWillBeSentLater() async {
        let repository = FakeRepository()
        repository.deleteResult = .queued
        await DeviceListViewModel(repository: repository, snackbar: snackbar).delete(Fixture.camera)
        #expect(snackbar.current?.text == "Removido. A remoção será enviada quando a conexão voltar.")
    }

    @Test func queuedCreateSaysItWillBeSentLater() async {
        let repository = FakeRepository()
        repository.createdDevice = Device(id: "local-1", name: "Nova", details: Fixture.camera.details, isPendingSync: true)
        let form = DeviceFormViewModel(mode: .create, repository: repository, snackbar: snackbar)
        form.name = "Nova"
        form.serial = "S"
        form.username = "u"
        form.password = "p"
        #expect(await form.save())
        #expect(snackbar.current?.text == "Sem conexão. O dispositivo será enviado quando a conexão voltar.")
    }

    @Test func infoShowsPendingRow() async throws {
        var pending = Fixture.camera
        pending.isPendingSync = true
        let viewModel = DeviceInfoViewModel(deviceID: "v1", repository: FakeRepository(devices: [pending]), snackbar: snackbar)
        let task = Task { await viewModel.start() }
        defer { task.cancel() }
        try await waitUntil { viewModel.device != nil }
        #expect(viewModel.rows.last?.value == "Aguardando conexão")
    }
}
