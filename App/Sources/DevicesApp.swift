import Data
import SwiftUI

@main
struct DevicesApp: App {
    var body: some Scene {
        WindowGroup {
            PlaceholderRootView()
        }
    }
}

/// Temporary root view for the foundation phase; replaced by the dashboard in the UI phase.
private struct PlaceholderRootView: View {
    private let status: String = {
        do {
            let config = try APIConfiguration.load(from: Bundle.main.infoDictionary)
            return "API: \(config.baseURL.host ?? "-") — token configurado"
        } catch {
            return "Token não configurado (veja o README)"
        }
    }()

    var body: some View {
        NavigationStack {
            Text(status)
                .padding()
                .navigationTitle("Meus dispositivos")
        }
    }
}
