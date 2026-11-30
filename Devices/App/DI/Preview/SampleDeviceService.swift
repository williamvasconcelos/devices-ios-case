#if DEBUG
    import Foundation

    /// A server that lives in memory: behaves like the API (ids, 404) without a network.
    actor SampleDeviceService: DeviceServiceProtocol {
        private var devices: [String: Device]
        private let error: DeviceError?

        init(devices: [Device], error: DeviceError?) {
            self.devices = Dictionary(uniqueKeysWithValues: devices.map { ($0.id, $0) })
            self.error = error
        }

        func fetchDevices(kind: DeviceKind) async throws -> [Device] {
            try await simulateLatency()
            return devices.values.filter { $0.kind == kind }
        }

        func create(_ draft: DeviceDraft) async throws -> Device {
            try await simulateLatency()
            let device = Device(id: UUID().uuidString, name: draft.name, details: draft.details)
            devices[device.id] = device
            return device
        }

        func update(id: String, with draft: DeviceDraft) async throws -> Device {
            try await simulateLatency()
            guard devices[id] != nil else { throw DeviceError.notFound }
            let device = Device(id: id, name: draft.name, details: draft.details)
            devices[id] = device
            return device
        }

        func delete(id: String, kind _: DeviceKind) async throws {
            try await simulateLatency()
            guard devices.removeValue(forKey: id) != nil else { throw DeviceError.notFound }
        }

        private func simulateLatency() async throws {
            try await Task.sleep(for: .milliseconds(300))
            if let error {
                throw error
            }
        }
    }
#endif
