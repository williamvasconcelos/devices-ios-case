#if DEBUG

    // Sample devices for previews and UI tests.

    enum SampleData {
        static let devices = [
            Device(
                id: "a1",
                name: "Central de alarme",
                details: .alarm(AlarmInfo(macAddress: "A0B1C2D3E4F5", password: "123456"))
            ),
            Device(
                id: "v1",
                name: "Câmera 1",
                details: .video(VideoInfo(serial: "ABCDE12345678", username: "admin", password: "1234"))
            ),
            Device(
                id: "v2",
                name: "Câmera 2",
                details: .video(VideoInfo(serial: "ABCDE12345679", username: "admin", password: "abcd"))
            )
        ]
    }
#endif
