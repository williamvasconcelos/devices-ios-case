// swift-tools-version: 6.0
import PackageDescription

/// Colors, spacing and reusable SwiftUI components from the style guide.
/// Kept as its own module: it knows nothing about devices, so any feature (or another app) can reuse it.
let package = Package(
    name: "DesignSystem",
    defaultLocalization: "pt-BR",
    platforms: [.iOS(.v16)],
    products: [.library(name: "DesignSystem", targets: ["DesignSystem"])],
    targets: [.target(name: "DesignSystem")]
)
