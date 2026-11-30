import DesignSystem
@testable import Devices
import SnapshotTesting
import SwiftUI
import Testing

/// The form's fields in their states: empty, with per-field errors, editing with invalid data.
/// The ViewModel is created with mocks and put in the wanted state before rendering, so no database or
/// network is involved. The navigation bar and the kind picker are system controls and stay out (see
/// `DeviceFormFieldsView`).
@MainActor
@Suite(.snapshots(record: .missing))
struct DeviceFormSnapshotTests {
    private func makeView(
        _ mode: DeviceFormViewModel.Mode,
        prepare: (DeviceFormViewModel) async -> Void = { _ in }
    ) async -> some View {
        let viewModel = withDependencies(.mock()) { DeviceFormViewModel(mode: mode) }
        await prepare(viewModel)
        return FieldsHost(viewModel: viewModel)
    }

    @Test(arguments: SnapshotAppearance.withoutLargeTextForEmptyFields)
    func test_form_newCameraIsEmpty(_ appearance: SnapshotAppearance) async {
        let view = await makeView(.create)
        assertComponentSnapshot(of: view, appearance: appearance)
    }

    @Test(arguments: SnapshotAppearance.withoutLargeTextForEmptyFields)
    func test_form_saveWithEmptyFieldsShowsErrorsPerField(_ appearance: SnapshotAppearance) async {
        let view = await makeView(.create) { _ = await $0.save() }
        assertComponentSnapshot(of: view, appearance: appearance)
    }

    @Test(arguments: SnapshotAppearance.allCases)
    func test_form_editingAnAlarmWithInvalidData(_ appearance: SnapshotAppearance) async {
        let view = await makeView(.edit(Fixture.alarm)) { viewModel in
            viewModel.macAddress = "A0B1"
            viewModel.password = "12345"
            _ = await viewModel.save()
        }
        assertComponentSnapshot(of: view, appearance: appearance)
    }
}

/// Gives the fields the focus state they need, as `DeviceFormView` does.
private struct FieldsHost: View {
    @ObservedObject var viewModel: DeviceFormViewModel
    @FocusState private var focus: DeviceField?

    var body: some View {
        DeviceFormFieldsView(viewModel: viewModel, focus: $focus) {}
            .padding(.horizontal, Spacing.l)
    }
}

extension SnapshotAppearance {
    /// At accessibility text sizes, the height of an empty text field (placeholder only) changes between iOS
    /// versions: 4 pt between iOS 26.0 and 26.3. That's the system's metric, not this app's layout, so forms with
    /// empty fields are checked in light and dark only. Large text is still covered by the filled alarm form,
    /// the card, the actions sheet, the empty states and the snackbar.
    static let withoutLargeTextForEmptyFields: [SnapshotAppearance] = [.light, .dark]
}
