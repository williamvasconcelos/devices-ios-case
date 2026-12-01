import Foundation

/// Dashboard state: local devices (from the database stream), the chip, the search and sync status. Also runs the
/// data actions the devices flow hands back (favorite from the actions sheet, confirmed removal).
@MainActor
final class DeviceListViewModel: ObservableObject, DeviceActionHandling {
    @Published var searchText = ""
    @Published var filter: DeviceFilter = .all
    @Published private(set) var allDevices: [Device] = []
    /// Drives the "Sem conexão" banner. Assumed online until the monitor says otherwise.
    @Published private(set) var isOnline = true
    /// Queued offline changes (deletes included, which have no row on screen). Shown in the banner.
    @Published private(set) var pendingCount = 0
    @Published private var hasLoadedLocal = false
    /// A sync got an answer (data or an error). Until then, an empty database means "still loading".
    @Published private var hasCompletedFirstSync = false
    @Published private var refreshError: DeviceError?

    @Injected(\.deviceRepository) private var repository
    @Injected(\.snackbar) private var snackbar
    @Injected(\.networkMonitor) private var network
    @Injected(\.isStorageTemporary) private var isStorageTemporary

    private var isRefreshing = false
    /// A refresh asked for while another was running (e.g. pull to refresh during a reconnect) runs right after it.
    private var rerunRequested = false

    var offlineBannerText: String {
        switch pendingCount {
        case 0: "Sem conexão. Você pode continuar usando o app; as alterações serão enviadas depois."
        case 1: "Sem conexão. 1 alteração aguardando envio."
        default: "Sem conexão. \(pendingCount) alterações aguardando envio."
        }
    }

    /// Shown above the list when the database on disk couldn't be opened (see `DependencyContainer.live()`).
    var storageWarning: String? {
        guard isStorageTemporary else { return nil }
        return "Não foi possível abrir os dados salvos no aparelho. Nesta sessão, nada fica guardado depois que o app é fechado."
    }

    var subtitle: String {
        allDevices.countText
    }

    var content: DeviceListContent {
        guard hasLoadedLocal else { return .loading }
        if allDevices.isEmpty {
            if refreshError == .offline {
                return .error("Conecte-se para carregar seus dispositivos, ou adicione um agora: ele será enviado depois.")
            }
            if let refreshError {
                return .error(refreshError.message)
            }
            return hasCompletedFirstSync ? .empty(.noDevices) : .loading
        }
        let visible = allDevices.filtered(by: filter, search: searchText)
        guard visible.isEmpty else { return .devices(visible) }
        let isSearching = !searchText.trimmingCharacters(in: .whitespaces).isEmpty
        return filter == .favorites && !isSearching ? .empty(.noFavorites) : .empty(.noResults)
    }

    /// Observes the database and the connection for as long as the calling task lives (use from `.task`).
    ///
    /// Structured child tasks, so `start()` returns only when all of them are done (in tests, the mock streams end
    /// and the test continues with every effect already applied, no waiting):
    /// - the database stream, which drives the list. Its first value asks for the first sync, so cached data is on
    ///   screen before any network result (an offline launch with cached data shows a snackbar, not an error);
    /// - the connection: the banner follows it right away, and a reconnection asks for a sync;
    /// - the sync worker, which runs the requested syncs one after another, so the observers never wait for the
    ///   network.
    func start() async {
        let (syncRequests, requestSync) = AsyncStream<Void>.makeStream()
        // The first sync, or a new try if the screen closed before the previous one got an answer. Decided here,
        // once, so it doesn't depend on which child task runs first.
        let needsFirstSync = !hasCompletedFirstSync
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                for await _ in syncRequests {
                    await self.refresh()
                }
            }
            group.addTask {
                await withTaskGroup(of: Void.self) { observers in
                    observers.addTask {
                        await self.observeDevices {
                            if needsFirstSync {
                                requestSync.yield()
                            }
                        }
                    }
                    observers.addTask { await self.observeNetwork { requestSync.yield() } }
                }
                requestSync.finish() // both streams ended (only in tests): the worker finishes what was asked, then stops
            }
        }
    }

    private func observeDevices(onFirstValue: @Sendable () -> Void) async {
        var isFirstValue = true
        for await devices in repository.devicesStream() {
            // Update the list and the "loaded" flag together, before any suspension point, so the screen never sees
            // devices while still reporting `.loading`.
            allDevices = devices
            hasLoadedLocal = true
            if isFirstValue {
                isFirstValue = false
                onFirstValue()
            }
            pendingCount = await repository.pendingChangesCount()
        }
    }

    private func observeNetwork(onReconnect: @Sendable () -> Void) async {
        for await online in network.updates() {
            let reconnected = online && !isOnline
            isOnline = online
            if reconnected {
                onReconnect() // queued changes go out with the sync
            }
        }
    }

    /// Syncs with the server: sends queued offline changes, then fetches the lists.
    func refresh() async {
        guard !isRefreshing else {
            rerunRequested = true
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }
        repeat {
            rerunRequested = false
            await performRefresh()
        } while rerunRequested && !Task.isCancelled
    }

    private func performRefresh() async {
        let outcome = await repository.refresh()
        guard let error = outcome.error else {
            refreshError = nil
            hasCompletedFirstSync = true
            announce(outcome.report)
            return
        }
        guard error != .cancelled else {
            // The screen closed (or the app left the foreground) mid-sync: nothing failed. What was already sent is
            // still worth telling, and the next appearance syncs again.
            announce(outcome.report)
            return
        }
        refreshError = error
        hasCompletedFirstSync = true
        if !outcome.report.rejected.isEmpty {
            announce(outcome.report) // a refused change outranks the connection error
        } else if !allDevices.isEmpty {
            // With local data on screen, a snackbar is enough; with nothing, the error state takes over.
            snackbar.error(error == .offline ? "Sem conexão. Mostrando os últimos dados sincronizados." : error.message)
        }
    }

    func toggleFavorite(_ device: Device) async {
        do {
            try await repository.setFavorite(!device.isFavorite, deviceID: device.id)
            snackbar.success(device.favoriteToggleMessage)
        } catch {
            snackbar.error(DeviceError(error).message)
        }
    }

    func delete(_ device: Device) async {
        do {
            let result = try await repository.delete(device)
            snackbar
                .success(result == .queued ? "Removido. A remoção será enviada quando a conexão voltar." : "Dispositivo removido")
        } catch {
            snackbar.error("Não foi possível remover. \(DeviceError(error).message)")
        }
    }

    /// Tells the user what happened to changes made offline.
    private func announce(_ report: SyncReport) {
        if !report.rejected.isEmpty {
            let names = report.rejected.joined(separator: ", ")
            snackbar.error("O servidor recusou alterações feitas offline: \(names). Elas foram descartadas.")
        } else if report.syncedCount > 0 {
            snackbar.success(report.syncedCount == 1
                ? "1 alteração feita offline foi sincronizada"
                : "\(report.syncedCount) alterações feitas offline foram sincronizadas")
        }
    }
}
