import DesignSystem
import Domain
import Presentation
import SwiftUI

/// Dashboard: search, filter chips and device cards. Reads only the local database through the ViewModel.
struct DeviceListScreen: View {
    let container: AppContainer
    @StateObject private var viewModel: DeviceListViewModel
    @State private var path: [String] = []
    @State private var actionsDevice: Device?
    @State private var pendingAction: (DeviceActionsSheet.Action, Device)?
    @State private var formMode: FormRoute?
    @State private var deviceToDelete: Device?
    @Environment(\.scenePhase) private var scenePhase

    init(container: AppContainer) {
        self.container = container
        _viewModel = StateObject(wrappedValue: container.makeListViewModel())
    }

    var body: some View {
        NavigationStack(path: $path) {
            list
                .navigationTitle("Meus dispositivos")
                .searchable(
                    text: $viewModel.searchText,
                    placement: .navigationBarDrawer(displayMode: .always),
                    prompt: "Pesquisar"
                )
                .refreshable { await viewModel.refresh() }
                .safeAreaInset(edge: .bottom) { addButton }
                .navigationDestination(for: String.self) { id in
                    DeviceInfoScreen(container: container, deviceID: id)
                }
        }
        .tint(Palette.primaryText)
        .task { await viewModel.start() }
        .onChange(of: scenePhase) { phase in
            if phase == .active {
                Task { await viewModel.refresh() }
            }
        }
        .sheet(item: $actionsDevice, onDismiss: runPendingAction) { device in
            DeviceActionsSheet(device: device) { action in
                pendingAction = (action, device)
                actionsDevice = nil
            }
            .selfSizingSheet()
        }
        .sheet(item: $formMode) { route in
            DeviceFormScreen(container: container, mode: route.mode)
        }
        .deleteConfirmation(for: $deviceToDelete) { device in
            Task { await viewModel.delete(device) }
        }
        // One host for the whole stack (pushed screens included). On the list it sits above the "Adicionar" button.
        .snackbarHost(container.snackbar, bottomPadding: path.isEmpty ? 64 : Spacing.s)
    }

    // MARK: - Content

    private var list: some View {
        List {
            header
                .listRowInsets(EdgeInsets(top: 0, leading: Spacing.l, bottom: Spacing.s, trailing: Spacing.l))
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)

            if case let .devices(devices) = viewModel.content {
                ForEach(devices) { device in
                    DeviceRow(device: device) { actionsDevice = device }
                        .contentShape(Rectangle())
                        .onTapGesture { path.append(device.id) }
                        .accessibilityAction(named: "Ver informações") { path.append(device.id) }
                        .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.l, bottom: Spacing.xs, trailing: Spacing.l))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { deviceToDelete = device } label: {
                                Label("Remover", systemImage: "trash")
                            }
                        }
                        .swipeActions(edge: .leading) {
                            Button { Task { await viewModel.toggleFavorite(device) } } label: {
                                Label(
                                    device.isFavorite ? "Desmarcar" : "Favoritar",
                                    systemImage: device.isFavorite ? "star.slash" : "star"
                                )
                            }
                            .tint(Palette.primary)
                        }
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .background(Palette.background)
        .overlay { stateOverlay }
        .animation(.default, value: viewModel.content)
        .animation(.default, value: viewModel.isOnline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text(viewModel.subtitle)
                .font(.footnote)
                .foregroundStyle(Palette.textSecondary)
                .accessibilityIdentifier("device-count")
            if !viewModel.isOnline {
                offlineBanner
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.s) {
                    ForEach(DeviceFilter.allCases, id: \.self) { filter in
                        FilterChip(filter.title, isSelected: viewModel.filter == filter) {
                            viewModel.filter = filter
                        }
                        .accessibilityIdentifier("chip-\(filter.rawValue)")
                    }
                }
            }
        }
    }

    private var offlineBanner: some View {
        Label {
            Text(viewModel.offlineBannerText)
        } icon: {
            Image(systemName: "wifi.slash")
        }
        .font(.footnote)
        .foregroundStyle(Palette.textPrimary)
        .padding(Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: Radius.card).fill(Palette.surfaceStrong))
        .transition(.opacity.combined(with: .move(edge: .top)))
        .accessibilityIdentifier("offline-banner")
    }

    @ViewBuilder private var stateOverlay: some View {
        switch viewModel.content {
        case .loading:
            ProgressView("Carregando dispositivos…")
        case .devices:
            EmptyView()
        case .empty(.noDevices):
            StateView(
                systemImage: "video.badge.plus",
                title: "Nenhum dispositivo",
                message: "Adicione uma câmera ou central de alarme para começar.",
                actionTitle: "Adicionar dispositivo"
            ) { formMode = FormRoute(mode: .create) }
        case .empty(.noFavorites):
            StateView(
                systemImage: "star",
                title: "Nenhum favorito",
                message: "Use o menu de um dispositivo para marcá-lo como favorito."
            )
        case .empty(.noResults):
            StateView(
                systemImage: "magnifyingglass",
                title: "Nada encontrado",
                message: "Nenhum dispositivo corresponde à busca e ao filtro atuais."
            )
        case let .error(message):
            StateView(
                systemImage: "wifi.exclamationmark",
                title: "Não foi possível carregar",
                message: message,
                actionTitle: "Tentar novamente"
            ) { Task { await viewModel.refresh() } }
        }
    }

    private var addButton: some View {
        Button { formMode = FormRoute(mode: .create) } label: {
            Label("Adicionar", systemImage: "plus")
                .font(.body.weight(.semibold))
                .foregroundStyle(Palette.textPrimary)
                .frame(maxWidth: .infinity, minHeight: 48)
                .background(Capsule().fill(Palette.surfaceStrong))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, Spacing.l)
        .padding(.bottom, Spacing.s)
        .background(Palette.background.opacity(0.95))
        .accessibilityIdentifier("add-device")
    }

    // MARK: - Actions

    /// Runs after the actions sheet is fully gone, so the next sheet/alert/push doesn't collide with it.
    private func runPendingAction() {
        guard let (action, device) = pendingAction else { return }
        pendingAction = nil
        switch action {
        case .info: path.append(device.id)
        case .edit: formMode = FormRoute(mode: .edit(device))
        case .toggleFavorite: Task { await viewModel.toggleFavorite(device) }
        case .delete: deviceToDelete = device
        }
    }
}

struct FormRoute: Identifiable {
    let id = UUID()
    let mode: DeviceFormViewModel.Mode
}

extension View {
    /// The prototype's "Remover dispositivo?" modal, as a native alert.
    func deleteConfirmation(for device: Binding<Device?>, onConfirm: @escaping (Device) -> Void) -> some View {
        alert("Remover dispositivo?", isPresented: Binding(
            get: { device.wrappedValue != nil },
            set: {
                if !$0 {
                    device.wrappedValue = nil
                }
            }
        ), presenting: device.wrappedValue) { target in
            Button("Remover", role: .destructive) { onConfirm(target) }
            Button("Cancelar", role: .cancel) {}
        } message: { target in
            Text("Você tem certeza que deseja remover “\(target.name)”?")
        }
    }
}

#if DEBUG
    #Preview("Lista") { DeviceListScreen(container: .preview()) }
    #Preview("Vazia") { DeviceListScreen(container: .preview(devices: [])) }
    #Preview("Erro") { DeviceListScreen(container: .preview(devices: [], remoteError: .offline)) }
    #Preview("Escuro, texto grande") {
        DeviceListScreen(container: .preview())
            .preferredColorScheme(.dark)
            .dynamicTypeSize(.accessibility2)
    }
#endif
