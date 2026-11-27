@testable import Data
import Domain
import Foundation
import Testing

/// Contract tests against the real API. Skipped unless `LIVE_API_TOKEN` is set, so CI and regular runs never
/// touch the server. Each test cleans up the devices it creates.
///
///     LIVE_API_TOKEN=... swift test --filter LiveAPITests
private let liveToken = ProcessInfo.processInfo.environment["LIVE_API_TOKEN"].flatMap { $0.isEmpty ? nil : $0 }

@Suite(.serialized, .enabled(if: liveToken != nil, "Set LIVE_API_TOKEN to run against the real API"))
struct LiveAPITests {
    private let api: DevicesAPI = {
        let url = URL(string: "http://squadapps.ddns-intelbras.com.br:37025")!
        return DevicesAPI(configuration: APIConfiguration(baseURL: url, token: liveToken ?? ""))
    }()

    private var unique: String {
        String(UUID().uuidString.replacingOccurrences(of: "-", with: "").prefix(12))
    }

    @Test func videoDeviceRoundTrip() async throws {
        let serial = "T\(unique)" // 13 chars: the server caps serials at 13
        let created = try await api.create(DeviceDraft(
            name: "Teste automatizado", details: .video(VideoInfo(serial: serial, username: "admin", password: "1234"))
        ))
        do {
            #expect(try await api.fetchDevices(kind: .video).contains { $0.id == created.id })

            let updated = try await api.update(id: created.id, with: DeviceDraft(
                name: "Teste editado", details: .video(VideoInfo(serial: serial, username: "root", password: "5678"))
            ))
            #expect(updated.name == "Teste editado")

            // Same serial again → 409.
            await #expect(throws: DeviceError.conflict) {
                _ = try await api.create(DeviceDraft(
                    name: "Duplicado", details: .video(VideoInfo(serial: serial, username: "a", password: "b"))
                ))
            }
        } catch {
            try? await api.delete(id: created.id, kind: .video)
            throw error
        }
        try await api.delete(id: created.id, kind: .video)
        await #expect(throws: DeviceError.notFound) { try await api.delete(id: created.id, kind: .video) }
    }

    @Test func alarmCentralRoundTrip() async throws {
        let created = try await api.create(DeviceDraft(
            name: "Central de teste", details: .alarm(AlarmInfo(macAddress: unique, password: "123456"))
        ))
        try await api.delete(id: created.id, kind: .alarm)
        #expect(created.kind == .alarm)
    }

    /// Documents the server's 400 format, which the OpenAPI spec doesn't describe.
    @Test func invalidAlarmIsRejectedWithMessages() async throws {
        do {
            let created = try await api.create(DeviceDraft(
                name: "Inválido", details: .alarm(AlarmInfo(macAddress: "XYZ", password: "1"))
            ))
            try? await api.delete(id: created.id, kind: .alarm)
            Issue.record("server accepted an invalid alarm central")
        } catch let DeviceError.invalidData(messages) {
            print("400 messages from the server:", messages)
            #expect(!messages.isEmpty)
        }
    }

    /// Probes length limits the OpenAPI spec doesn't document.
    @Test func reportsUndocumentedLimits() async throws {
        let long = String(repeating: "x", count: 300)
        for draft in [
            DeviceDraft(name: long, details: .video(VideoInfo(serial: "S\(unique)", username: long, password: long))),
            DeviceDraft(name: long, details: .alarm(AlarmInfo(macAddress: unique, password: "1234")))
        ] {
            do {
                let created = try await api.create(draft)
                print("accepted 300-char values for \(draft.kind)")
                try await api.delete(id: created.id, kind: created.kind)
            } catch let DeviceError.invalidData(messages) {
                print("limits for \(draft.kind):", messages)
            }
        }
    }
}
