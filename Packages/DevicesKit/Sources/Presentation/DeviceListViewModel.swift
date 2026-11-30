import Domain
import Foundation

/// Dashboard state: local devices (from the database stream), the chip, the search and sync status.
@MainActor
public final class DeviceListViewModel: ObservableObject {
    public enum Content: Equatable {
        case loading
        case devices([Device])
        case empty(EmptyReason)
        /// Nothing stored locally and the first sync failed.
        case error(String)
    }

    public enum EmptyReason: Equatable {
        case noDevices, noFavorites, noResults
    }

    @Published public var searchText = ""
    @Published public var filter: DeviceFilter = .all
    @Published public private(set) var allDevices: [Device] = []
    @Published public private(set) var isRefreshing = false
    /// Drives the "Sem conexão" banner. Assumed online until the monitor says otherwise.
    @Published public private(set) var isOnline = true
    @Published private var hasLoadedLocal = false
    @Published private var hasFinishedFirstRefresh = false
    @Published private var refreshError: DeviceError?

    private let repository: DeviceRepository
    private let snackbar: SnackbarCenter
    private let network: NetworkMonitoring?

    public init(repository: DeviceRepository, snackbar: SnackbarCenter, network: NetworkMonitoring? = nil) {
        self.repository = repository
        self.snackbar = snackbar
        self.network = network
    }

    /// Queued offline changes (deletes included, which have no row on screen). Shown in the banner.
    @Published public private(set) var pendingCount = 0
    /// A refresh asked for while another was running (e.g. the connection came back mid-refresh) runs right after it.
    private var rerunRequested = false

    public var offlineBannerText: String {
        switch pendingCount {
        case 0: "Sem conexão. Você pode continuar usando o app; as alterações serão enviadas depois."
        case 1: "Sem conexão. 1 alteração aguardando envio."
        default: "Sem conexão. \(pendingCount) alterações aguardando envio."
        }
    }

    public var subtitle: String {
        pluralDevices(allDevices.count)
    }

    public var content: Content {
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

    /// Observes the database for as long as the calling task lives (use from `.task`).
    /// The first sync starts after the first local emission, so cached data is on screen before any network result
    /// (and an offline launch with cached data shows a snackbar, not an error screen).
    /// Also watches connectivity: when the connection comes back, queued offline changes are sent and the list synced.
    public func start() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.observeDevices() }
            group.addTask { await self.observeNetwork() }
        }
    }

    private func observeDevices() async {
        var firstRefresh: Task<Void, Never>?
        defer { firstRefresh?.cancel() }
        for await devices in repository.devicesStream() {
            // Update the list and the "loaded" flag together, before any suspension point, so the screen never sees
            // devices while still reporting `.loading`.
            allDevices = devices
            if !hasLoadedLocal {
                hasLoadedLocal = true
                firstRefresh = Task { await self.refresh() }
            }
            pendingCount = await repository.pendingChangesCount()
        }
    }

    private func observeNetwork() async {
        guard let network else { return }
        for await online in network.updates() {
            let reconnected = online && !isOnline
            isOnline = online
            if reconnected {
                await refresh()
            }
        }
    }

    public func refresh() async {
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

    public func toggleFavorite(_ device: Device) async {
        do {
            try await repository.setFavorite(!device.isFavorite, deviceID: device.id)
            snackbar.success(device.isFavorite ? "Removido dos favoritos" : "Adicionado aos favoritos")
        } catch {
            snackbar.error(deviceError(error).message)
        }
    }

    public func delete(_ device: Device) async {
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
