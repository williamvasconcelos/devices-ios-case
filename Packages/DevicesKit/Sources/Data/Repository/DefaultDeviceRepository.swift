import Domain

/// Offline-first repository: the UI reads only from the local store; the server is reached for refresh and writes,
/// and every successful server response is written to the local store, which then notifies observers.
public final class DefaultDeviceRepository: DeviceRepository {
    private let remote: DevicesRemoteDataSource
    private let local: DevicesLocalDataSource

    public init(remote: DevicesRemoteDataSource, local: DevicesLocalDataSource) {
        self.remote = remote
        self.local = local
    }

    public func devicesStream() -> AsyncStream<[Device]> {
        local.devicesStream()
    }

    public func deviceStream(id: String) -> AsyncStream<Device?> {
        let source = local.devicesStream()
        return AsyncStream { continuation in
            let task = Task {
                var hasEmitted = false
                var last: Device?
                for await devices in source {
                    let device = devices.first { $0.id == id }
                    if !hasEmitted || device != last { // only real changes reach the screen
                        continuation.yield(device)
                        hasEmitted = true
                        last = device
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// Both lists are fetched in parallel. Each kind is synced on its own, so if only one request fails,
    /// the other kind is still updated and the local data of the failed kind is kept as it was.
    public func refresh() async throws {
        async let video = result { try await self.remote.fetchDevices(kind: .video) }
        async let alarm = result { try await self.remote.fetchDevices(kind: .alarm) }
        var firstError: DeviceError?
        for (kind, outcome) in await [(DeviceKind.video, video), (.alarm, alarm)] {
            switch outcome {
            case let .success(devices):
                try await storage { try await self.local.replaceDevices(ofKind: kind, with: devices) }
            case let .failure(error):
                firstError = firstError ?? error
            }
        }
        if let firstError {
            throw firstError
        }
    }

    public func create(_ draft: DeviceDraft) async throws -> Device {
        try validate(draft)
        let created = try await mapped { try await self.remote.create(draft.normalized()) }
        try await storage { try await self.local.upsert(created) }
        return created
    }

    public func update(id: String, with draft: DeviceDraft) async throws -> Device {
        try validate(draft)
        let updated = try await mapped { try await self.remote.update(id: id, with: draft.normalized()) }
        try await storage { try await self.local.upsert(updated) }
        // Server data plus the local favorite flag, which `upsert` never touches.
        return try await storage { try await self.local.device(id: id) } ?? updated
    }

    public func delete(_ device: Device) async throws {
        do {
            try await mapped { try await self.remote.delete(id: device.id, kind: device.kind) }
        } catch DeviceError.notFound {
            // Already gone on the server (e.g. removed elsewhere): finish the job locally.
        }
        try await storage { try await self.local.deleteDevice(id: device.id) }
    }

    public func setFavorite(_ isFavorite: Bool, deviceID: String) async throws {
        try await storage { try await self.local.setFavorite(isFavorite, deviceID: deviceID) }
    }

    // MARK: - Private

    private func validate(_ draft: DeviceDraft) throws {
        guard draft.validate().isEmpty else { throw DeviceError.invalidData([]) }
    }

    private func result<T>(_ work: @Sendable () async throws -> T) async -> Result<T, DeviceError> {
        do { return try await .success(mapped(work)) } catch { return .failure(error as? DeviceError ?? .unknown) }
    }

    @discardableResult
    private func mapped<T>(_ work: () async throws -> T) async throws -> T {
        do { return try await work() } catch let error as DeviceError { throw error } catch { throw DeviceError.unknown }
    }

    private func storage<T>(_ work: () async throws -> T) async throws -> T {
        do { return try await work() } catch { throw DeviceError.storage }
    }
}
