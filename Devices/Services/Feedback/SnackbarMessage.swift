/// A message shown by the snackbar.
struct SnackbarMessage: Equatable, Identifiable, Sendable {
    let id: Int
    let text: String
    let style: SnackbarStyle
}
