import DesignSystem
import SwiftUI

/// Dashboard: search, filter chips and device cards. Reads only the local database through the ViewModel and
/// reports navigation (info, actions, add) to the `DevicesCoordinator`.
struct DeviceListView: View {
    @ObservedObject var viewModel: DeviceListViewModel
    @EnvironmentObject private var coordinator: DevicesCoordinator
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        list
            .navigationTitle("Meus dispositivos")
            .searchable(
                text: $viewModel.searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Pesquisar"
            )
            .refreshable { await viewModel.refresh() }
            .safeAreaInset(edge: .bottom) { addButton }
            .task { await viewModel.start() }
            .onChange(of: scenePhase) { phase in
                if phase == .active {
                    Task { await viewModel.refresh() }
                }
            }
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
                    DeviceRowView(device: device) { coordinator.showActions(for: device) }
                        .contentShape(Rectangle())
                        .onTapGesture { coordinator.showInfo(deviceID: device.id) }
                        .accessibilityAction(named: "Ver informações") { coordinator.showInfo(deviceID: device.id) }
                        .listRowInsets(EdgeInsets(top: Spacing.xs, leading: Spacing.l, bottom: Spacing.xs, trailing: Spacing.l))
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) { coordinator.requestDelete(device) } label: {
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
            ) { coordinator.showCreateForm() }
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
        Button { coordinator.showCreateForm() } label: {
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
}

#if DEBUG
    #Preview("Lista") { PreviewWithDependencies(.preview()) { DevicesCoordinatorView() } }
    #Preview("Vazia") { PreviewWithDependencies(.preview(devices: [])) { DevicesCoordinatorView() } }
    #Preview("Erro") { PreviewWithDependencies(.preview(devices: [], remoteError: .offline)) { DevicesCoordinatorView() } }
    #Preview("Escuro, texto grande") {
        PreviewWithDependencies(.preview()) {
            DevicesCoordinatorView()
                .preferredColorScheme(.dark)
                .dynamicTypeSize(.accessibility2)
        }
    }
#endif
