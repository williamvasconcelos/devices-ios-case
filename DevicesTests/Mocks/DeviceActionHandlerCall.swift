/// A data action the coordinator handed to `DeviceActionHandlerMock`.
enum DeviceActionHandlerCall: Equatable {
    case toggleFavorite(id: String)
    case delete(id: String)
}
