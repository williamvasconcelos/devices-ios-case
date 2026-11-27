@testable import Data
import Domain
import Foundation
import Testing

struct DevicesAPITests {
    @Test func listsVideoDevicesWithAuthHeader() async throws {
        let client = StubHTTPClient(.status(200, """
        {"count":1,"data":[{"id":"v1","name":"Garagem","serial":"ABC","username":"admin","password":"1234"}]}
        """))
        let devices = try await DevicesAPI(configuration: Fixture.config, client: client).fetchDevices(kind: .video)

        #expect(devices == [Device(
            id: "v1",
            name: "Garagem",
            details: .video(VideoInfo(serial: "ABC", username: "admin", password: "1234"))
        )])
        let request = try #require(await client.requests.first)
        #expect(request.httpMethod == "GET")
        #expect(request.url?.absoluteString == "http://api.test:37025/video-devices")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer test-token")
    }

    @Test func listsAlarmCentrals() async throws {
        let client = StubHTTPClient(.status(200, """
        {"count":1,"data":[{"id":"a1","name":"Casa","macAddress":"A0B1C2D3E4F5","password":"1234"}]}
        """))
        let devices = try await DevicesAPI(configuration: Fixture.config, client: client).fetchDevices(kind: .alarm)
        #expect(devices.map(\.kind) == [.alarm])
        #expect(await client.requests.first?.url?.path == "/alarm-centrals")
    }

    @Test func createsAlarmWithNormalizedBody() async throws {
        let client = StubHTTPClient(.status(201, """
        {"id":"a9","name":"Nova central","macAddress":"A0B1C2D3E4F5","password":"1234"}
        """))
        let created = try await DevicesAPI(configuration: Fixture.config, client: client).create(Fixture.alarmDraft)

        #expect(created.id == "a9")
        let request = try #require(await client.requests.first)
        #expect(request.httpMethod == "POST")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        let body = try JSONSerialization.jsonObject(with: #require(request.httpBody)) as? [String: String]
        #expect(body == ["name": "Nova central", "macAddress": "A0B1C2D3E4F5", "password": "1234"])
    }

    @Test func updatesWithPatchOnTheDevicePath() async throws {
        let client = StubHTTPClient(.status(200, """
        {"id":"v1","name":"Nova câmera","serial":"S1","username":"u","password":"p"}
        """))
        _ = try await DevicesAPI(configuration: Fixture.config, client: client).update(id: "v1", with: Fixture.videoDraft)
        let request = try #require(await client.requests.first)
        #expect(request.httpMethod == "PATCH")
        #expect(request.url?.path == "/video-devices/v1")
    }

    @Test func deletesOnTheDevicePath() async throws {
        let client = StubHTTPClient(.status(200, ""))
        try await DevicesAPI(configuration: Fixture.config, client: client).delete(id: "a1", kind: .alarm)
        let request = try #require(await client.requests.first)
        #expect(request.httpMethod == "DELETE")
        #expect(request.url?.path == "/alarm-centrals/a1")
    }

    /// Bodies below are the real responses observed from the API.
    @Test(arguments: [
        (401, #"{"statusCode":401,"message":"Unauthorized"}"#, DeviceError.unauthorized),
        (403, "", .unauthorized),
        (404, #"{"statusCode":404,"message":"Video Device not found.","error":"Not Found"}"#, .notFound),
        (409, #"{"statusCode":409,"message":"Conflict"}"#, .conflict),
        (500, #"{"statusCode":500,"message":"Internal server error"}"#, .server(statusCode: 500)),
        (
            400,
            #"{"statusCode":400,"message":["name should not be empty"],"error":"Bad Request"}"#,
            .invalidData(["name should not be empty"])
        )
    ])
    func mapsHTTPErrors(status: Int, body: String, expected: DeviceError) async {
        let api = DevicesAPI(configuration: Fixture.config, client: StubHTTPClient(.status(status, body)))
        await #expect(throws: expected) { try await api.fetchDevices(kind: .video) }
    }

    @Test(arguments: [
        (URLError.Code.notConnectedToInternet, DeviceError.offline),
        (.cannotConnectToHost, .offline),
        (.networkConnectionLost, .timeout),
        (.timedOut, .timeout),
        (.badServerResponse, .unknown)
    ])
    func mapsTransportErrors(code: URLError.Code, expected: DeviceError) async {
        let api = DevicesAPI(configuration: Fixture.config, client: StubHTTPClient(.failure(code)))
        await #expect(throws: expected) { try await api.fetchDevices(kind: .alarm) }
    }

    @Test func malformedJSONIsInvalidResponse() async {
        let api = DevicesAPI(configuration: Fixture.config, client: StubHTTPClient(.status(200, #"{"count":1}"#)))
        await #expect(throws: DeviceError.invalidResponse) { try await api.fetchDevices(kind: .video) }
    }

    @Test func unconfiguredSourceAlwaysReportsMissingConfiguration() async {
        await #expect(throws: DeviceError.missingConfiguration) {
            try await UnconfiguredRemoteDataSource().fetchDevices(kind: .video)
        }
    }
}
