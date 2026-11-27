import SwiftUI

/// A bottom sheet as tall as its content (`.presentationDetents([.height])` is iOS 16; `.fitted` doesn't exist).
/// Follows Dynamic Type because the height is measured, not hard-coded.
private struct SelfSizingSheet: ViewModifier {
    @State private var height: CGFloat = 320

    func body(content: Content) -> some View {
        let binding = $height
        content
            .fixedSize(horizontal: false, vertical: true)
            .background(GeometryReader { proxy in
                Color.clear.preference(key: HeightKey.self, value: proxy.size.height)
            })
            .onPreferenceChange(HeightKey.self) { newHeight in
                Task { @MainActor in binding.wrappedValue = newHeight }
            }
            .presentationDetents([.height(height)])
            .presentationDragIndicator(.visible)
    }

    private struct HeightKey: PreferenceKey {
        static let defaultValue: CGFloat = 320
        static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
            value = max(value, nextValue())
        }
    }
}

extension View {
    func selfSizingSheet() -> some View {
        modifier(SelfSizingSheet())
    }
}
