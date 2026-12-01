@testable import Devices

@MainActor
extension DependencyContainer {
    /// A container made only of mocks.
    static func mock(
        repository: DeviceRepositoryMock = DeviceRepositoryMock(),
        network: NetworkMonitorMock = NetworkMonitorMock(true),
        snackbar: SnackbarServiceMock = SnackbarServiceMock(),
        isStorageTemporary: Bool = false
    ) -> DependencyContainer {
        DependencyContainer(
            deviceRepository: repository,
            networkMonitor: network,
            snackbar: snackbar,
            snackbarPresenter: SnackbarService(),
            isStorageTemporary: isStorageTemporary
        )
    }
}

/// Creates the system under test with `container` as the source of every `@Injected` dependency.
/// The container is task-local: it applies only inside `make`, so parallel tests never share mocks.
/// Without it, `@Injected` stops the run (see `DependencyContainer.shared`): no test can reach the real app.
@MainActor
func withDependencies<T>(_ container: DependencyContainer, _ make: () -> T) -> T {
    DependencyContainer.$scoped.withValue(container, operation: make)
}
