@testable import Devices
import Testing

/// Offline behavior seen from the screens: banner, queued writes and what happens when the connection returns.
@MainActor
struct OfflineViewModelTests {
    let repository = DeviceRepositoryMock()
    let snackbar = SnackbarServiceMock()

    private func makeListSUT(network: NetworkMonitorMock = NetworkMonitorMock(true)) -> DeviceListViewModel {
        withDependencies(.mock(repository: repository, network: network, snackbar: snackbar)) {
            DeviceListViewModel()
        }
    }

    @Test func test_start_whenConnectionComesBack_sendsQueueAndAnnouncesIt() async {
        repository.emissions = [[Fixture.camera]]
        repository.syncReport = SyncReport(syncedCount: 2)
        let sut = makeListSUT(network: NetworkMonitorMock(false, true))

        await sut.start()

        #expect(sut.isOnline)
        // First sync on launch + the sync on reconnect (if they overlap, the second runs right after the first).
        #expect(repository.calls == [.syncPendingChanges, .refresh, .syncPendingChanges, .refresh])
        #expect(snackbar.last == .success("2 alterações feitas offline foram sincronizadas"))
    }

    @Test func test_start_whileOffline_showsBannerWithPendingCount() async {
        repository.emissions = [[Fixture.camera]]
        repository.pendingCount = 1 // e.g. a queued delete: no row on screen, still counted
        let sut = makeListSUT(network: NetworkMonitorMock(false))

        await sut.start()

        #expect(!sut.isOnline)
        #expect(sut.offlineBannerText == "Sem conexão. 1 alteração aguardando envio.")
    }

    @Test func test_start_offlineWithNothingStored_invitesToAddAnyway() async {
        repository.refreshResult = .failure(.offline)
        let sut = makeListSUT()

        await sut.start()

        let invitation = "Conecte-se para carregar seus dispositivos, ou adicione um agora: ele será enviado depois."
        #expect(sut.content == .error(invitation))
    }

    @Test func test_refresh_whenServerRefusesQueuedChanges_explainsWhichOnes() async {
        repository.syncReport = SyncReport(rejected: ["Garagem"])
        let sut = makeListSUT()

        await sut.refresh()

        #expect(snackbar.last == .error("O servidor recusou alterações feitas offline: Garagem. Elas foram descartadas."))
    }

    @Test func test_refresh_whenFetchFailsAfterRefusal_stillAnnouncesTheRefusal() async {
        repository.syncReport = SyncReport(rejected: ["Garagem"])
        repository.refreshResult = .failure(.timeout)
        let sut = makeListSUT()

        await sut.refresh()

        #expect(snackbar.messages == [.error("O servidor recusou alterações feitas offline: Garagem. Elas foram descartadas.")])
    }

    @Test func test_refresh_askedDuringAnotherRefresh_runsRightAfterIt() async {
        let sut = makeListSUT()

        async let first: Void = sut.refresh()
        async let second: Void = sut.refresh() // e.g. reconnect while pulling to refresh
        _ = await (first, second)

        #expect(repository.calls == [.syncPendingChanges, .refresh, .syncPendingChanges, .refresh])
    }

    @Test func test_delete_whenQueued_saysItWillBeSentLater() async {
        repository.deleteResult = .success(.queued)
        let sut = makeListSUT()

        await sut.delete(Fixture.camera)

        #expect(snackbar.last == .success("Removido. A remoção será enviada quando a conexão voltar."))
    }

    @Test func test_save_whenCreateIsQueued_saysItWillBeSentLater() async {
        repository.createResult = .success(
            Device(id: "local-1", name: "Nova", details: Fixture.camera.details, isPendingSync: true)
        )
        let sut = withDependencies(.mock(repository: repository, snackbar: snackbar)) {
            DeviceFormViewModel(mode: .create)
        }
        sut.name = "Nova"
        sut.serial = "S"
        sut.username = "u"
        sut.password = "p"

        let saved = await sut.save()

        #expect(saved)
        #expect(snackbar.last == .success("Sem conexão. O dispositivo será enviado quando a conexão voltar."))
    }

    @Test func test_info_withPendingDevice_showsSyncRow() async {
        var pending = Fixture.camera
        pending.isPendingSync = true
        repository.emissions = [[pending]]
        let sut = withDependencies(.mock(repository: repository, snackbar: snackbar)) {
            DeviceInfoViewModel(deviceID: "v1")
        }

        await sut.start()

        #expect(sut.rows.last?.value == "Aguardando conexão")
    }
}
