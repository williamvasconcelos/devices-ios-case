#if DEBUG
    import SwiftUI

    /// Runs a SwiftUI preview with its own container (the ViewModels resolve `@Injected` from it).
    struct PreviewWithDependencies<Content: View>: View {
        private let content: () -> Content

        init(_ container: DependencyContainer, @ViewBuilder content: @escaping () -> Content) {
            DependencyContainer.shared = container
            self.content = content
        }

        var body: some View {
            content()
        }
    }
#endif
