import Foundation

/// Dashboard state: local devices (from the database stream), the chip, the search and sync status.
@MainActor
final class DeviceListViewModel: ObservableObject {
    enum Content: Equatable {
        case loading
        case devices([Device])
        case empty(EmptyReason)
        /// Nothing stored locally and the first sync failed.
        case error(String)
    }

    enum EmptyReason: Equatable {
        case noDevices, noFavorites, noResults
    }

    @Published var searchText = ""
    @Published var filter: DeviceFilter = .all
    @Published private(set) var allDevices: [Device] = []
    @Published private(set) var isRefreshing = false
    /// Drives the "Sem conexão" banner. Assumed online until the monitor says otherwise.
    @Published private(set) var isOnline = true
    @Published private var hasLoadedLocal = false
    @Published private var hasFinishedFirstRefresh = false
    @Published private var refreshError: DeviceError?

    @Injected(\.deviceRepository) private var repository
    @Injected(\.snackbar) private var snackbar
    @Injected(\.networkMonitor) private var network

    /// Queued offline changes (deletes included, which have no row on screen). Shown in the banner.
    @Published private(set) var pendingCount = 0
    /// A refresh asked for while another was running (e.g. the connection came back mid-refresh) runs right after it.
    private var rerunRequested = false

    var offlineBannerText: String {
        switch pendingCount {
        case 0: "Sem conexão. Você pode continuar usando o app; as alterações serão enviadas depois."
        case 1: "Sem conexão. 1 alteração aguardando envio."
        default: "Sem conexão. \(pendingCount) alterações aguardando envio."
        }
    }

    var subtitle: String {
        pluralDevices(allDevices.count)
    }

    var content: Content {
        guard hasLoadedLocal else { return .loading }
        if allDevices.isEmpty {
            if refreshError == .offline {
                return .error("Conecte-se para carregar seus dispositivos, ou adicione um agora: ele será enviado depois.")
            }
            if let refreshError {
                return .error(refreshError.message)
            }
            return hasFinishedFirstRefresh ? .empty(.noDevices) : .loading
        }
        let visible = allDevices.filtered(by: filter, search: searchText)
        guard visible.isEmpty else { return .devices(visible) }
        let isSearching = !searchText.trimmingCharacters(in: .whitespaces).isEmpty
        return filter == .favorites && !isSearching ? .empty(.noFavorites) : .empty(.noResults)
    }

    /// Observes the database and the connection for as long as the calling task lives (use from `.task`).
    ///
    /// Three structured child tasks, so `start()` returns only when all of them are done (in tests, the mock
    /// streams end and the test continues with every effect already applied, no waiting):
    /// - the database stream, which drives the list;
    /// - the first sync, started after the first local emission, so cached data is on screen before any
    ///   network result (an offline launch with cached data shows a snackbar, not an error screen);
    /// - the connection: when it comes back, queued offline changes are sent and the list synced.
    func start() async {
        let (firstLoad, firstLoadSignal) = AsyncStream<Void>.makeStream()
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                await self.observeDevices { firstLoadSignal.yield() }
                firstLoadSignal.finish()
            }
            group.addTask {
                for await _ in firstLoad {
                    await self.refresh()
                    break
                }
            }
            group.addTask { await self.observeNetwork() }
        }
    }

    private func observeDevices(onFirstLoad: @Sendable () -> Void) async {
        for await devices in repository.devicesStream() {
            // Update the list and the "loaded" flag together, before any suspension point, so the screen never sees
            // devices while still reporting `.loading`.
            allDevices = devices
            if !hasLoadedLocal {
                hasLoadedLocal = true
                onFirstLoad()
            }
            pendingCount = await repository.pendingChangesCount()
        }
    }

    private func observeNetwork() async {
        for await online in network.updates() {
            let reconnected = online && !isOnline
            isOnline = online
            if reconnected {
                await refresh()
            }
        }
    }

    func refresh() async {
        guard !isRefreshing else {
            rerunRequested = true
            return
        }
        isRefreshing = true
        defer {
            isRefreshing = false
            hasFinishedFirstRefresh = true
        }
        repeat {
            rerunRequested = false
            await performRefresh()
        } while rerunRequested
    }

    /// Sends the outbox first and keeps its report, so changes the server refused are announced even if the
    /// list fetch that follows fails.
    private func performRefresh() async {
        let sent = await repository.syncPendingChanges()
        do {
            let more = try await repository.refresh()
            refreshError = nil
            announce(SyncReport(syncedCount: sent.syncedCount + more.syncedCount, rejected: sent.rejected + more.rejected))
        } catch {
            let error = deviceError(error)
            refreshError = error
            if !sent.rejected.isEmpty {
                announce(sent) // a refused change outranks the connection error
            } else if !allDevices.isEmpty {
                // With local data on screen, a snackbar is enough; with nothing, the error state takes over.
                snackbar.error(error == .offline ? "Sem conexão. Mostrando os últimos dados sincronizados." : error.message)
            }
        }
    }

    func toggleFavorite(_ device: Device) async {
        do {
            try await repository.setFavorite(!device.isFavorite, deviceID: device.id)
            snackbar.success(device.isFavorite ? "Removido dos favoritos" : "Adicionado aos favoritos")
        } catch {
            snackbar.error(deviceError(error).message)
        }
    }

    func delete(_ device: Device) async {
        do {
            let result = try await repository.delete(device)
            snackbar
                .success(result == .queued ? "Removido. A remoção será enviada quando a conexão voltar." : "Dispositivo removido")
        } catch {
            snackbar.error("Não foi possível remover. \(deviceError(error).message)")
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
