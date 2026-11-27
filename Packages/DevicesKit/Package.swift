// swift-tools-version: 6.0
import PackageDescription

/// Modules, from the inside out:
/// - Domain: entities, business rules and repository contracts. No framework imports besides Foundation.
/// - Data: API client, Core Data store, repository implementation and sync. Depends on Domain.
/// - Presentation: ViewModels and user-facing messages. No SwiftUI, so they're tested on the host.
/// - DesignSystem: colors, typography and reusable SwiftUI components from the style guide.
/// macOS is declared only so `swift test` can run the package tests on the host, without a simulator.
let package = Package(
    name: "DevicesKit",
    defaultLocalization: "pt-BR",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "Domain", targets: ["Domain"]),
        .library(name: "Data", targets: ["Data"]),
        .library(name: "Presentation", targets: ["Presentation"]),
        .library(name: "DesignSystem", targets: ["DesignSystem"])
    ],
    targets: [
        .target(name: "Domain"),
        .target(name: "Data", dependencies: ["Domain"]),
        .target(name: "Presentation", dependencies: ["Domain"]),
        .target(name: "DesignSystem"),
        .testTarget(name: "DomainTests", dependencies: ["Domain"]),
        .testTarget(name: "DataTests", dependencies: ["Data", "Domain"]),
        .testTarget(name: "PresentationTests", dependencies: ["Presentation", "Domain"])
    ]
)
