import SwiftUI
import TaisetsuCore

struct HomeView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    let repository: AnniversaryRepository
    let reconciliationCoordinator: ReconciliationCoordinator
    @Binding var requestedAnniversaryID: UUID?
    @State private var viewModel: HomeViewModel
    @State private var selectedID: UUID?
    @State private var columnVisibility = NavigationSplitViewVisibility.all
    @State private var preferredCompactColumn = NavigationSplitViewColumn.sidebar
    @State private var foldPosture = TaisetsuFoldPosture.standard
    @State private var isFocusCanvas = false
    @State private var showingNew = false
    @State private var editingRecord: AnniversaryRecord?
    @State private var showingFilters = false

    init(
        repository: AnniversaryRepository,
        reconciliationCoordinator: ReconciliationCoordinator,
        requestedAnniversaryID: Binding<UUID?> = .constant(nil)
    ) {
        self.repository = repository
        self.reconciliationCoordinator = reconciliationCoordinator
        _requestedAnniversaryID = requestedAnniversaryID
        _viewModel = State(initialValue: HomeViewModel(repository: repository))
        #if DEBUG
            let screenshotSection = AppStoreScreenshotData.initialSection(in: CommandLine.arguments)
            _editingRecord = State(
                initialValue: screenshotSection == "editor"
                    ? repository.fetch().first(where: \.isPinned)
                    : nil
            )
        #endif
    }

    var body: some View {
        // List beside detail on regular width; collapses to a push stack on compact width. Keeping
        // one split view across size classes preserves the selection as iPhone Duo opens and closes.
        NavigationSplitView(
            columnVisibility: $columnVisibility,
            preferredCompactColumn: $preferredCompactColumn
        ) {
            list
                .navigationTitle("Taisetsu")
                .searchable(text: $viewModel.query, prompt: "Search names, notes, categories, or tags")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Button(
                            "Filter",
                            systemImage: viewModel.hasActiveFilter
                                ? "line.3.horizontal.decrease.circle.fill"
                                : "line.3.horizontal.decrease.circle"
                        ) {
                            showingFilters = true
                        }
                    }
                    #if compiler(>=6.4)
                        if #available(iOS 27.0, *) {
                            addItem.visibilityPriority(.high)
                        } else {
                            addItem
                        }
                    #else
                        addItem
                    #endif
                }
                .navigationSplitViewColumnWidth(min: 310, ideal: 360, max: 430)
        } detail: {
            detail
        }
        .navigationSplitViewStyle(.balanced)
        .taisetsuObserveFoldPosture($foldPosture)
        .onAppear {
            viewModel.load()
            consumeRequestedDeepLink()
        }
        .onChange(of: requestedAnniversaryID) {
            consumeRequestedDeepLink()
        }
        .onChange(of: selectedID) {
            preferredCompactColumn = selectedID == nil ? .sidebar : .detail
        }
        .onChange(of: horizontalSizeClass) { _, newClass in
            if newClass != .regular {
                isFocusCanvas = false
            }
            syncColumnVisibility()
        }
        .onChange(of: foldPosture) {
            syncColumnVisibility()
        }
        .onChange(of: isFocusCanvas) {
            syncColumnVisibility()
        }
        .onChange(of: viewModel.sections) {
            if let selectedID, !viewModel.containsRecord(id: selectedID) {
                self.selectedID = nil
            }
            consumeRequestedDeepLink()
        }
        .sheet(isPresented: $showingNew) {
            AnniversaryEditorView(repository: repository) { _, _ in
                viewModel.load()
                Task { await reconciliationCoordinator.reconcile() }
            }
        }
        .sheet(item: $editingRecord) { record in
            AnniversaryEditorView(
                repository: repository,
                record: record,
                onDeleted: {
                    viewModel.load()
                    Task { await reconciliationCoordinator.reconcile() }
                }
            ) { _, _ in
                viewModel.load()
                Task { await reconciliationCoordinator.reconcile() }
            }
        }
        .sheet(isPresented: $showingFilters) {
            FilterView(viewModel: viewModel)
        }
    }

    private var addItem: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button("Add Important Day", systemImage: "plus") { showingNew = true }
                .accessibilityIdentifier("add-anniversary")
        }
    }

    @ViewBuilder
    private var list: some View {
        switch viewModel.state {
        case .loading:
            ProgressView("Loading important days…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .empty:
            ContentUnavailableView {
                Label("No important days yet", systemImage: "calendar.badge.plus")
            } description: {
                Text("Keep birthdays, anniversaries, and every day worth looking forward to close.")
            } actions: {
                Button("Add Important Day") { showingNew = true }
                    .buttonStyle(.borderedProminent)
            }
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding()
        case .failed(let message):
            ContentUnavailableView(
                "Unable to Load Important Days",
                systemImage: "exclamationmark.triangle",
                description: Text(message)
            )
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding()
        case .content:
            content
        }
    }

    private var content: some View {
        List(selection: $selectedID) {
            if horizontalSizeClass == .regular, !viewModel.categories.isEmpty {
                categoryIndexStrip
                    .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 6, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            if let hero = viewModel.hero {
                heroRow(hero)
                    .accessibilityAddTraits(isShownInDetail(hero) ? .isSelected : [])
                    .tag(hero.id)
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 12, trailing: 16))
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color.clear)
            }
            section("Pinned", items: withoutHero(viewModel.sections.pinned))
            section("Upcoming", items: withoutHero(viewModel.sections.upcoming))
            section("Ongoing", items: withoutHero(viewModel.sections.ongoing))
            section("Past", items: withoutHero(viewModel.sections.ended))
        }
        .listStyle(.plain)
        .refreshable { viewModel.load() }
    }

    private var categoryIndexStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                indexPill(
                    title: "All",
                    symbol: nil,
                    accent: .primary,
                    isSelected: viewModel.categoryID == nil
                ) {
                    viewModel.categoryID = nil
                }
                ForEach(viewModel.categories) { category in
                    indexPill(
                        title: category.displayName(),
                        symbol: category.symbolName,
                        accent: CategoryStyle.color(for: category.colorToken),
                        isSelected: viewModel.categoryID == category.id
                    ) {
                        viewModel.categoryID = viewModel.categoryID == category.id ? nil : category.id
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func indexPill(
        title: String,
        symbol: String?,
        accent: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(isSelected ? .white : accent)
                }
                Text(LocalizedStringKey(title))
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 6)
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .background(
                isSelected
                    ? (symbol == nil ? Color.accentColor : accent) : Color(uiColor: .secondarySystemFill),
                in: Capsule()
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func heroRow(_ hero: AnniversaryPresentation) -> some View {
        if horizontalSizeClass == .regular {
            AnniversaryCompactHighlightRow(
                presentation: hero,
                isSelected: isShownInDetail(hero)
            )
        } else {
            AnniversaryHeroCard(presentation: hero)
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let presentation = viewModel.detailPresentation(selectedID: selectedID) {
            AnniversaryDetailView(
                presentation: presentation,
                foldPosture: foldPosture,
                standCandidates: standCandidates,
                isFocusCanvas: $isFocusCanvas,
                onSelectStandCandidate: { id in
                    selectedID = id
                },
                onEdit: {
                    selectedID = presentation.id
                    editingRecord = presentation.record
                },
                onSync: { await reconciliationCoordinator.reconcile() }
            )
            .id(presentation.id)
        } else if viewModel.state == .empty {
            ContentUnavailableView("No important days yet", systemImage: "calendar")
        } else if viewModel.state == .content {
            ContentUnavailableView.search(text: viewModel.query)
        }
    }

    private var standCandidates: [AnniversaryPresentation] {
        Array(viewModel.sections.all.prefix(8))
    }

    private func syncColumnVisibility() {
        let wantsFullCanvas =
            (foldPosture.isTabletop || foldPosture.isBook || isFocusCanvas)
            && viewModel.detailPresentation(selectedID: selectedID) != nil
        columnVisibility = wantsFullCanvas ? .detailOnly : .all
    }

    private func consumeRequestedDeepLink() {
        guard let targetID = requestedAnniversaryID,
            viewModel.containsRecord(id: targetID)
        else { return }
        selectedID = targetID
        preferredCompactColumn = .detail
        requestedAnniversaryID = nil
    }

    private func isShownInDetail(_ presentation: AnniversaryPresentation) -> Bool {
        viewModel.detailPresentation(selectedID: selectedID)?.id == presentation.id
    }

    private func withoutHero(_ items: [AnniversaryPresentation]) -> [AnniversaryPresentation] {
        items.filter { $0.id != viewModel.hero?.id }
    }

    @ViewBuilder
    private func section(_ title: LocalizedStringKey, items: some Collection<AnniversaryPresentation>)
        -> some View
    {
        if !items.isEmpty {
            Section {
                ForEach(Array(items)) { presentation in
                    AnniversaryRow(presentation: presentation)
                        .tag(presentation.id)
                        .contextMenu {
                            Button {
                                try? viewModel.setPinned(
                                    id: presentation.id,
                                    isPinned: !presentation.record.isPinned
                                )
                                Task { await reconciliationCoordinator.reconcile() }
                            } label: {
                                if presentation.record.isPinned {
                                    Label("Unpin", systemImage: "pin")
                                } else {
                                    Label("Pin", systemImage: "pin")
                                }
                            }
                            Button("Edit", systemImage: "pencil") { editingRecord = presentation.record }
                            Button("Delete", systemImage: "trash", role: .destructive) {
                                try? viewModel.delete(id: presentation.id)
                                Task { await reconciliationCoordinator.reconcile() }
                            }
                        }
                }
            } header: {
                Text(title)
                    .font(.headline)
            }
        }
    }
}

private struct FilterView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Bindable var viewModel: HomeViewModel

    var body: some View {
        NavigationStack {
            List {
                Section("Category (single selection)") {
                    filterRow(
                        AppLocalization.string("All Categories", locale: locale),
                        selected: viewModel.categoryID == nil
                    ) {
                        viewModel.categoryID = nil
                    }
                    ForEach(viewModel.categories) { category in
                        filterRow(category.displayName(), selected: viewModel.categoryID == category.id) {
                            viewModel.categoryID = category.id
                        }
                    }
                }
                Section("Tags (multiple selection)") {
                    ForEach(viewModel.tags) { tag in
                        filterRow(tag.name, selected: viewModel.requiredTagIDs.contains(tag.id)) {
                            if viewModel.requiredTagIDs.contains(tag.id) {
                                viewModel.requiredTagIDs.remove(tag.id)
                            } else {
                                viewModel.requiredTagIDs.insert(tag.id)
                            }
                        }
                    }
                }
            }
            .taisetsuReadableForm()
            .navigationTitle("Filter")
            .navigationBarTitleDisplayMode(.inline)
            .taisetsuCompactSheetToolbar()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
        }
    }

    private func filterRow(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Text(title).foregroundStyle(.primary)
                Spacer()
                if selected { Image(systemName: "checkmark") }
            }
        }
    }
}
