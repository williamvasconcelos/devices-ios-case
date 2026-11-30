/// A message the snackbar mock received.
enum RecordedSnackbarMessage: Equatable {
    case success(String)
    case error(String)
}
