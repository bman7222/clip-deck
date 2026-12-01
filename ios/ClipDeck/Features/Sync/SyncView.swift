import SwiftData
import SwiftUI

/// Sends every card made offline to desktop Anki through AnkiConnect, and shows each card's status.
struct SyncView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(SettingsStore.self) private var settings
    @Query(sort: \PendingCard.createdAt, order: .reverse) private var cards: [PendingCard]

    @State private var isSyncing = false
    @State private var progress: (done: Int, total: Int) = (0, 0)
    @State private var summary: SyncSummary?
    @State private var showSettings = false
    @State private var preview: CardPreviewRequest?
    /// The card whose "Delete this card?" prompt is open (its row's trash button is the anchor).
    @State private var pendingDelete: UUID?
    /// A card deleted from its preview: removed once the preview has closed, so the sheet never shows a deleted card.
    @State private var deleteAfterPreview: PendingCard?

    private let store = FileStore.live

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: Spacing.m) {
                        Text(waiting.isEmpty ? "Everything is in Anki." : waitingText)
                            .font(.deckTitle)
                            .foregroundStyle(Theme.ink)
                            .accessibilityIdentifier("sync.waiting")
                        if let problem = settings.anki.setupProblem {
                            ErrorBanner(message: problem, actionTitle: "Open Anki settings") { showSettings = true }
                        } else {
                            Text("Open Anki on your computer and connect this phone to the same network, then sync.")
                                .font(.deckCallout)
                                .foregroundStyle(Theme.inkSoft)
                        }
                        Button {
                            Task { await sync() }
                        } label: {
                            Group {
                                if isSyncing {
                                    Label("Syncing \(min(progress.done + 1, progress.total)) of \(progress.total)…", systemImage: "arrow.triangle.2.circlepath")
                                } else {
                                    Label(waiting.count == 1 ? "Sync 1 card" : "Sync \(waiting.count) cards", systemImage: "arrow.triangle.2.circlepath")
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(DeckPrimaryButtonStyle())
                        .disabled(isSyncing || waiting.isEmpty || settings.anki.setupProblem != nil)
                        .accessibilityIdentifier("sync.start")
                        if let summary {
                            Text(summary.message)
                                .font(.deckCallout)
                                .foregroundStyle(summary.stoppedReason == nil && summary.failed == 0 ? Theme.ink : Theme.danger)
                                .accessibilityIdentifier("sync.summary")
                        }
                    }
                    .padding(.vertical, Spacing.s)
                }

                if !sections.unsynced.isEmpty {
                    Section("Cards") {
                        ForEach(sections.unsynced) { card in
                            row(card)
                                // Not a full swipe: a long swipe must ask first, never delete.
                                .swipeActions(allowsFullSwipe: false) {
                                    if !isSyncing {
                                        Button("Delete", systemImage: "trash", role: .destructive) { pendingDelete = card.id }
                                    }
                                }
                        }
                    }
                }

                // Cards already in Anki: read-only, so no swipe action and no buttons (CardStatusRow hides them).
                if !sections.synced.isEmpty {
                    Section {
                        ForEach(sections.synced) { card in row(card) }
                    } header: {
                        Text("Already synced cards").accessibilityIdentifier("sync.syncedSection")
                    }
                }
            }
            // A sync moves its cards from "Cards" down to here: a short ease-out crossfade (rows fade, never slide, so
            // Reduce Motion needs no other variant).
            .animation(.easeOut(duration: 0.25), value: sections.synced.map(\.id))
            .navigationTitle("Sync to Anki")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }.disabled(isSyncing)
                }
            }
            .sheet(isPresented: $showSettings) { AnkiSettingsView() }
            .sheet(item: $preview, onDismiss: {
                if let card = deleteAfterPreview {
                    deleteAfterPreview = nil
                    delete(card)
                }
            }) { request in
                CardPreviewView(card: request.card, startEditing: request.edit) { deleteAfterPreview = request.card }
            }
            .interactiveDismissDisabled(isSyncing)
        }
    }

    private var waiting: [PendingCard] { cards.filter { $0.status.needsSync } }

    private var sections: CardSections { CardSections(cards) }

    private func row(_ card: PendingCard) -> some View {
        CardStatusRow(
            card: card, isBusy: isSyncing,
            onOpen: { preview = CardPreviewRequest(card: card) },
            onEdit: { preview = CardPreviewRequest(card: card, edit: true) },
            isConfirmingDelete: Binding(
                get: { pendingDelete == card.id },
                set: { if !$0 { pendingDelete = nil } }
            ),
            onAskDelete: { pendingDelete = card.id },
            onDelete: { delete(card) }
        )
        .transition(.opacity)
    }

    private var waitingText: String {
        waiting.count == 1 ? "1 card waiting to sync" : "\(waiting.count) cards waiting to sync"
    }

    private func sync() async {
        guard let client = AnkiConnectClient(settings: settings.anki) else {
            summary = SyncSummary(stoppedReason: AnkiError.notConfigured.localizedDescription)
            return
        }
        isSyncing = true
        summary = nil
        let syncer = CardSyncer(transport: client, settings: settings.anki, mediaFolder: store.cardMediaFolder)
        let result = await syncer.sync(cards) { done, total in
            progress = (done, total)
        }
        try? context.save()
        summary = result
        isSyncing = false
    }

    private func delete(_ card: PendingCard) {
        guard card.status != .synced else { return }
        CardDraft.discardMedia(id: card.id, store: store)
        withAnimation(.easeOut(duration: 0.25)) { context.delete(card) }
        try? context.save()
    }
}

/// One card in the list: the row opens the preview, the pencil opens it in edit mode (not for cards already in Anki).
private struct CardStatusRow: View {
    let card: PendingCard
    let isBusy: Bool
    let onOpen: () -> Void
    let onEdit: () -> Void
    @Binding var isConfirmingDelete: Bool
    let onAskDelete: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: Spacing.s) {
            Button(action: onOpen) {
                HStack(alignment: .top, spacing: Spacing.m) {
                    Image(systemName: card.status.icon)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(card.status.tint)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(card.fields[CardField.sentence.rawValue] ?? "(no sentence)")
                            .font(.deckBody)
                            // Cards already in Anki read quieter: nothing here is left to do.
                            .foregroundStyle(card.status == .synced ? Theme.inkSoft : Theme.ink)
                            .lineLimit(2)
                        Text("\(card.showName) \(card.episodeTitle), \(TimeFormat.clock(card.startMs))")
                            .font(.deckCaption)
                            .foregroundStyle(Theme.inkSoft)
                            .lineLimit(2)
                        if let error = card.lastError, card.status == .failed {
                            Text(error)
                                .font(.deckCaption)
                                .foregroundStyle(Theme.danger)
                        }
                    }
                    .multilineTextAlignment(.leading)
                }
                .padding(Spacing.s)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(DeckPressStyle(scale: 0.98, wash: 0.06))
            .accessibilityValue(card.status.label)
            .accessibilityHint("Opens the card preview")
            .accessibilityIdentifier("sync.card.row")

            if card.status != .synced {
                Button(action: onEdit) { Image(systemName: "pencil") }
                    .buttonStyle(DeckIconButtonStyle())
                    .disabled(isBusy)
                    .accessibilityLabel("Edit card")
                    .accessibilityIdentifier("sync.card.edit")
                Button(action: onAskDelete) { Image(systemName: "trash") }
                    .buttonStyle(DeckIconButtonStyle(isDestructive: true))
                    .disabled(isBusy)
                    .accessibilityLabel("Delete card")
                    .accessibilityIdentifier("sync.card.delete")
                    .deleteConfirmation(isPresented: $isConfirmingDelete, sentence: card.fields[CardField.sentence.rawValue], onDelete: onDelete)
            }
        }
    }
}

extension View {
    /// The "Delete this card?" prompt every way of deleting goes through. Attach it to the button that opens it, so it
    /// grows from there. The card's sentence is the message.
    func deleteConfirmation(isPresented: Binding<Bool>, sentence: String?, onDelete: @escaping () -> Void) -> some View {
        confirmationDialog("Delete this card?", isPresented: isPresented, titleVisibility: .visible) {
            Button("Delete", role: .destructive, action: onDelete)
                .accessibilityIdentifier("sync.delete.confirm")
        } message: {
            Text(sentence.flatMap { $0.isEmpty ? nil : $0 } ?? "This also deletes its clip and screenshot.")
        }
    }
}

extension CardStatus {
    var icon: String {
        switch self {
        case .pending: "clock.fill"
        case .synced: "checkmark.circle.fill"
        case .failed: "exclamationmark.circle.fill"
        case .duplicate: "equal.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .pending: Theme.pending
        case .synced: Theme.accent
        case .failed: Theme.danger
        case .duplicate: Theme.inkSoft
        }
    }

    var label: String {
        switch self {
        case .pending: "Waiting to sync"
        case .synced: "In Anki"
        case .failed: "Failed"
        case .duplicate: "Already in Anki"
        }
    }
}
