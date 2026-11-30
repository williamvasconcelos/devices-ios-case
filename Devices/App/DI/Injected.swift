/// Resolves a dependency from the current `DependencyContainer`:
///
/// ```swift
/// @Injected(\.deviceRepository) private var repository
/// ```
///
/// The value is resolved once, when the owner is created, and never changes afterwards. Tests create the
/// owner inside `DependencyContainer.$scoped.withValue(mockContainer) { ... }` to get mocks instead.
@MainActor
@propertyWrapper
struct Injected<Value> {
    let wrappedValue: Value

    init(_ keyPath: KeyPath<DependencyContainer, Value>) {
        wrappedValue = DependencyContainer.current[keyPath: keyPath]
    }
}
