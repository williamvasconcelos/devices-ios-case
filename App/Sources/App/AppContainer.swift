import Data
import Domain
import Foundation
import os
import Presentation

/// Composition root: the only place that knows concrete types. Everything else receives protocols.
@MainActor
final class AppContainer {
    let repository: DeviceRepository
    let snackbar: SnackbarCenter
    let network: NetworkMonitoring

    init(repository: DeviceRepository, network: NetworkMonitoring, snackbar: SnackbarCenter = SnackbarCenter()) {
        self.repository = repository
        self.network = network
        self.snackbar = snackbar
    }

    /// Production wiring: Core Data on disk + the real API (or a remote that explains the missing token).
    static func live() -> AppContainer {
        let logger = Logger(subsystem: "com.williamvasconcelos.devices", category: "AppContainer")
        let remote: DevicesRemoteDataSource
        do {
            remote = try DevicesAPI(configuration: APIConfiguration.load(from: Bundle.main.infoDictionary))
        } catch {
            logger.error("API not configured: \(String(describing: error)). See README → Configuração do token.")
            remote = UnconfiguredRemoteDataSource()
        }
        let local: DevicesLocalDataSource
        do {
            local = try CoreDataDevicesStore(storeType: .persistent)
        } catch {
            // Keep the app usable (online only) instead of crashing if the database can't open.
            logger.fault("Persistent store failed to load: \(String(describing: error)). Using in-memory store.")
            // swiftlint:disable:next force_try
            local = try! CoreDataDevicesStore(storeType: .inMemory)
        }
        return AppContainer(repository: DefaultDeviceRepository(remote: remote, local: local), network: NetworkMonitor())
    }

    func makeListViewModel() -> DeviceListViewModel {
        DeviceListViewModel(repository: repository, snackbar: snackbar, network: network)
    }

    func makeFormViewModel(_ mode: DeviceFormViewModel.Mode) -> DeviceFormViewModel {
        DeviceFormViewModel(mode: mode, repository: repository, snackbar: snackbar)
    }

    func makeInfoViewModel(deviceID: String) -> DeviceInfoViewModel {
        DeviceInfoViewModel(deviceID: deviceID, repository: repository, snackbar: snackbar)
    }
}
