import DesignSystem
@testable import Devices
import SnapshotTesting
import SwiftUI
import UIKit

/// The appearances every component is checked in.
enum SnapshotAppearance: String, CaseIterable, Sendable {
    case light
    case dark
    /// First accessibility text size (same size for SwiftUI and for UIKit controls), in light mode.
    case largeText

    var colorScheme: ColorScheme {
        self == .dark ? .dark : .light
    }

    var dynamicTypeSize: DynamicTypeSize {
        self == .largeText ? .accessibility1 : .large
    }

    var traits: UITraitCollection {
        UITraitCollection(traitsFrom: [
            UITraitCollection(displayScale: 3),
            UITraitCollection(userInterfaceStyle: self == .dark ? .dark : .light),
            UITraitCollection(preferredContentSizeCategory: self == .largeText ? .accessibilityMedium : .large)
        ])
    }
}

/// Snapshot of a component, as wide as an iPhone and as tall as its content.
///
/// Determinism: fixed width, scale and appearance, and the same simulator runtime family (iOS 26) locally and
/// in CI. `perceptualPrecision` absorbs anti-aliasing differences between minor iOS versions, not layout changes.
@MainActor
func assertComponentSnapshot(
    of view: some View,
    appearance: SnapshotAppearance,
    width: CGFloat = 393,
    fileID: StaticString = #fileID,
    file: StaticString = #filePath,
    testName: String = #function,
    line: UInt = #line,
    column: UInt = #column
) {
    // Fixed width, height from the content: like a row in a list, text wraps instead of being truncated.
    let framed = view
        .frame(width: width)
        .fixedSize(horizontal: false, vertical: true)
        .transaction { $0.disablesAnimations = true } // captured right after layout: nothing may be mid-animation
        .padding(.vertical, Spacing.m)
        .background(Palette.background)
        .environment(\.colorScheme, appearance.colorScheme)
        .dynamicTypeSize(appearance.dynamicTypeSize)
    // Every pixel must match (`precision: 1`), each within the eye's tolerance (`perceptualPrecision: 0.98`), which
    // absorbs anti-aliasing differences between iOS versions. Allowing a share of pixels to differ entirely
    // (`precision` below 1) let a text color change pass unnoticed.
    assertSnapshot(
        of: framed,
        as: .image(precision: 1, perceptualPrecision: 0.98, layout: .sizeThatFits, traits: appearance.traits),
        named: appearance.rawValue,
        fileID: fileID,
        file: file,
        testName: testName,
        line: line,
        column: column
    )
}
