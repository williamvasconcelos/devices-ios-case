@testable import Devices

// A call the repository mock received, in order.

enum RepositoryCall: Equatable {
    case syncPendingChanges
    case refresh
    case create(name: String)
    case update(id: String, name: String)
    case delete(id: String)
    case setFavorite(id: String, isFavorite: Bool)
}
