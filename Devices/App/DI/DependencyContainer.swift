import Foundation
import os

/// Composition root: the only place that creates concrete types. Everything else asks for protocols,
/// ViewModels through `@Injected`, lower layers (repository, services) through their initializers.
///
/// Which container is used:
/// - in the app, `shared`, set once at launch (`live()`, or sample data for UI tests);
/// - in unit tests, a container scoped to the test with `DependencyContainer.$scoped.withValue(...)`. It's a
///   task-local value, so each test sees only its own mocks and tests can run in parallel without touching
///   global state.
struct DependencyContainer: Sendable {
    var deviceRepository: any DeviceRepositoryProtocol
    var networkMonitor: any NetworkMonitorProtocol
    /// What ViewModels use to report results.
    var snackbar: any SnackbarServiceProtocol
    /// What the snackbar host on screen observes. Same object as `snackbar` in the app.
    var snackbarPresenter: SnackbarService
    /// True when the database on disk couldn't be opened and an in-memory one is used instead: the app works, but
    /// nothing survives a restart. The list tells the user.
    var isStorageTemporary = false

    @TaskLocal static var scoped: DependencyContainer?

    /// Created on first use, so the app can install another container (UI tests, previews) before that.
    @MainActor static var shared: DependencyContainer {
        get {
            if let installed {
                return installed
            }
            // A unit test reached this point without its own container. Building the real app here would quietly
            // use the database on disk and the real API (with the developer's token), so stop right away instead.
            precondition(
                !ProcessInfo.processInfo.isRunningUnitTests,
                "No dependency container in this test: create the subject inside withDependencies(.mock(...)) { ... }"
            )
            let live = DependencyContainer.live()
            installed = live
            return live
        }
        set { installed = newValue }
    }

    @MainActor private static var installed: DependencyContainer?

    @MainActor static var current: DependencyContainer {
        scoped ?? shared
    }
}

@MainActor
extension DependencyContainer {
    /// Production wiring: Core Data on disk, the real API (or a service that explains the missing token) and
    /// the system network monitor.
    static func live() -> DependencyContainer {
        let service: DeviceServiceProtocol
        do {
            service = try DeviceService(configuration: APIConfiguration.load(from: Bundle.main.infoDictionary))
        } catch {
            Logger.app.error("API not configured: \(String(describing: error), privacy: .public). See README.")
            service = UnconfiguredDeviceService()
        }
        let localStore: DeviceLocalStoreProtocol
        var isStorageTemporary = false
        do {
            localStore = try DeviceLocalStore(storeType: .persistent)
        } catch {
            // Keep the app usable (the list explains that nothing will be kept) instead of crashing.
            Logger.app.fault("Persistent store failed to load: \(String(describing: error), privacy: .public)")
            // An in-memory store only fails if the model itself is broken: nothing sensible is left to do then.
            // swiftlint:disable:next force_try
            localStore = try! DeviceLocalStore(storeType: .inMemory)
            isStorageTemporary = true
        }
        let snackbar = SnackbarService()
        return DependencyContainer(
            deviceRepository: DeviceRepository(service: service, localStore: localStore),
            networkMonitor: NetworkMonitor(),
            snackbar: snackbar,
            snackbarPresenter: snackbar,
            isStorageTemporary: isStorageTemporary
        )
    }
}
