/// Operation feedback (success or error) shown by the snackbar. ViewModels depend on this protocol only;
/// `SnackbarService` shows the messages on screen and tests use `SnackbarServiceMock`.
@MainActor
protocol SnackbarServiceProtocol: AnyObject, Sendable {
    func success(_ text: String)
    func error(_ text: String)
}
