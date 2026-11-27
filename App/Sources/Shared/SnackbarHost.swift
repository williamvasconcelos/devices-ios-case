import DesignSystem
import Presentation
import SwiftUI
import UIKit

/// Shows the shared `SnackbarCenter` message at the bottom of the view it's applied to.
struct SnackbarHost: ViewModifier {
    @ObservedObject var center: SnackbarCenter
    /// Extra space to keep clear at the bottom (e.g. a fixed button).
    var bottomPadding: CGFloat = Spacing.s
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let message = center.current {
                SnackbarView(message: message.text, isError: message.style == .error)
                    .padding(.bottom, bottomPadding)
                    .id(message.id)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
                    .onTapGesture { center.dismiss() }
                    .onAppear { UIAccessibility.post(notification: .announcement, argument: message.text) }
                    .accessibilityAddTraits(.isStaticText)
                    .accessibilityIdentifier("snackbar")
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: center.current)
    }
}

extension View {
    func snackbarHost(_ center: SnackbarCenter, bottomPadding: CGFloat = Spacing.s) -> some View {
        modifier(SnackbarHost(center: center, bottomPadding: bottomPadding))
    }
}
