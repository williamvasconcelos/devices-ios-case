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
        repository.refreshOutcome = SyncOutcome(report: SyncReport(syncedCount: 2))
        let sut = makeListSUT(network: NetworkMonitorMock(false, true))

        await sut.start()

        #expect(sut.isOnline)
        #expect(repository.calls == [.refresh, .refresh]) // the first sync on launch + the sync on reconnect
        #expect(snackbar.last == .success("2 alterações feitas offline foram sincronizadas"))
    }

    /// Waits on events only (the sync reaching the gate, the network script being handled): no clock involved.
    /// The time limit just keeps a regression (a network loop that waits for the sync) from hanging the run. It is
    /// generous because on a CI runner the main actor can stay busy rendering snapshots for over a minute, and
    /// every step of this test waits for its turn there.
    @Test(.timeLimit(.minutes(5)))
    func test_start_whileTheReconnectSyncRuns_theBannerStillFollowsTheConnection() async {
        let gate = TestGate()
        repository.emissions = [] // no database value: the only sync is the one the reconnection asks for
        repository.refreshGate = gate // and it doesn't finish until the test says so
        let (handled, signalHandled) = AsyncStream<Void>.makeStream()
        let sut = makeListSUT(network: NetworkMonitorMock(false, true, false) { signalHandled.yield() })

        async let running: Void = sut.start()
        await gate.someoneIsWaiting() // the reconnection's sync is running, held at the gate...
        for await _ in handled { // ...and every connection change after it was still handled
            break
        }

        #expect(!sut.isOnline)
        #expect(repository.calls == [.refresh])
        await gate.open()
        await running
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
        repository.refreshOutcome = SyncOutcome(error: .offline)
        let sut = makeListSUT()

        await sut.start()

        let invitation = "Conecte-se para carregar seus dispositivos, ou adicione um agora: ele será enviado depois."
        #expect(sut.content == .error(invitation))
    }

    @Test func test_refresh_whenServerRefusesQueuedChanges_explainsWhichOnes() async {
        repository.refreshOutcome = SyncOutcome(report: SyncReport(rejected: ["Garagem"]))
        let sut = makeListSUT()

        await sut.refresh()

        #expect(snackbar.last == .error("O servidor recusou alterações feitas offline: Garagem. Elas foram descartadas."))
    }

    @Test func test_refresh_whenFetchFailsAfterRefusal_stillAnnouncesTheRefusal() async {
        repository.refreshOutcome = SyncOutcome(report: SyncReport(rejected: ["Garagem"]), error: .timeout)
        let sut = makeListSUT()

        await sut.refresh()

        #expect(snackbar.messages == [.error("O servidor recusou alterações feitas offline: Garagem. Elas foram descartadas.")])
    }

    @Test func test_refresh_askedDuringAnotherRefresh_runsRightAfterIt() async {
        let sut = makeListSUT()

        async let first: Void = sut.refresh()
        async let second: Void = sut.refresh() // e.g. reconnect while pulling to refresh
        _ = await (first, second)

        #expect(repository.calls == [.refresh, .refresh])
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

        #expect(sut.rows.last?.value == "Aguardando sincronização")
    }
}
