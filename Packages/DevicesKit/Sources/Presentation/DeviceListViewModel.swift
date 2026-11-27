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
    @Published private var hasLoadedLocal = false
    @Published private var hasFinishedFirstRefresh = false
    @Published private var refreshError: DeviceError?

    private let repository: DeviceRepository
    private let snackbar: SnackbarCenter

    public init(repository: DeviceRepository, snackbar: SnackbarCenter) {
        self.repository = repository
        self.snackbar = snackbar
    }

    public var subtitle: String {
        pluralDevices(allDevices.count)
    }

    public var content: Content {
        guard hasLoadedLocal else { return .loading }
        if allDevices.isEmpty {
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
    public func start() async {
        var firstRefresh: Task<Void, Never>?
        defer { firstRefresh?.cancel() }
        for await devices in repository.devicesStream() {
            allDevices = devices
            if !hasLoadedLocal {
                hasLoadedLocal = true
                firstRefresh = Task { await self.refresh() }
            }
        }
    }

    public func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer {
            isRefreshing = false
            hasFinishedFirstRefresh = true
        }
        do {
            try await repository.refresh()
            refreshError = nil
        } catch {
            let error = deviceError(error)
            refreshError = error
            // With local data on screen, a snackbar is enough; with nothing, the error state takes over.
            if !allDevices.isEmpty {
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
            try await repository.delete(device)
            snackbar.success("Dispositivo removido")
        } catch {
            snackbar.error("Não foi possível remover. \(deviceError(error).message)")
        }
    }
}
