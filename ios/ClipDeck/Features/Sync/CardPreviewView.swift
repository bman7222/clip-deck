@preconcurrency import AVFoundation
import SwiftData
import SwiftUI
import UIKit

/// What the Sync screen's sheet shows: one card, opened to read or (with `edit`) to change.
struct CardPreviewRequest: Identifiable {
    let card: PendingCard
    var edit = false
    var id: UUID { card.id }
}

/// A card as it will arrive in Anki, drawn in Clip Deck's own look (it works offline and does not render the note type's
/// template). Every part sits under its Anki field. A card that isn't in Anki yet can be edited here; edits stay in
/// Clip Deck and never go to Anki.
struct CardPreviewView: View {
    let card: PendingCard
    /// Called after the user confirms "Delete this card?"; the preview closes and the Sync screen removes the card.
    var onDelete: () -> Void = {}

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(SettingsStore.self) private var settings

    @State private var isEditing: Bool
    @State private var values: [CardField: String]
    @State private var audioPlayer: AVAudioPlayer?
    @State private var savedCount = 0
    @State private var confirmingDelete = false

    private let image: UIImage?
    private let audioURL: URL?

    /// The text fields in card order; the sentence leads, so it is drawn on its own above the rest.
    private static let textFields = CardField.editable + [.source]
    private static let sentenceFont = Font.system(.title, design: .rounded, weight: .bold)

    init(card: PendingCard, startEditing: Bool = false, onDelete: @escaping () -> Void = {}) {
        self.card = card
        self.onDelete = onDelete
        _isEditing = State(initialValue: startEditing && card.status != .synced)
        _values = State(initialValue: Self.values(of: card))
        image = Self.existingFile(card.imageFileName).flatMap { UIImage(contentsOfFile: $0.path(percentEncoded: false)) }
        audioURL = Self.existingFile(card.audioFileName)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.l) {
                    cardSurface
                    statusNote
                    if card.status != .synced && !isEditing { deleteButton }
                }
                .padding(Spacing.l)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isEditing)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("sync.preview")
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.shell)
            .navigationTitle(isEditing ? "Edit card" : "Card preview")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .interactiveDismissDisabled(isEditing)
            .sensoryFeedback(.success, trigger: savedCount)
            .onDisappear { audioPlayer?.stop() }
        }
    }

    // MARK: Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if isEditing {
            ToolbarItem(placement: .topBarLeading) {
                Button("Cancel") { isEditing = false }
                    .accessibilityIdentifier("sync.edit.cancel")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Save", action: save)
                    .font(.deckHeadline)
                    .accessibilityIdentifier("sync.edit.save")
            }
        } else {
            if card.status != .synced {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Edit", action: beginEditing)
                        .accessibilityIdentifier("sync.preview.edit")
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("Done") { dismiss() }
                    .font(.deckHeadline)
                    .accessibilityIdentifier("sync.preview.done")
            }
        }
    }

    // MARK: The card

    /// The card's surface. Its corners are `Radius.tile` and everything inside sits 12 pt in, so the inner corners are
    /// `Radius.control` (26 - 12 = 14).
    private var cardSurface: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.tile, style: .continuous)
        return VStack(alignment: .leading, spacing: Spacing.l) {
            VStack(alignment: .leading, spacing: Spacing.s) {
                header(.image)
                picture
            }
            fieldBlock(.sentence, font: Self.sentenceFont)
            VStack(alignment: .leading, spacing: Spacing.s) {
                header(.audio)
                audioRow
            }
            Rectangle().fill(Theme.hairline).frame(height: 1)
            ForEach(Self.textFields.filter { $0 != .sentence }) { field in
                fieldBlock(field, font: .deckBody)
            }
        }
        .padding(Spacing.m)
        .background(Theme.panel, in: shape)
        .overlay { shape.strokeBorder(Theme.hairline, lineWidth: 1) }
        .layeredShadow(strength: 0.6)
    }

    @ViewBuilder
    private var picture: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        if let image {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(shape)
                .overlay { shape.strokeBorder(Theme.hairline, lineWidth: 1) }
                .frame(maxWidth: .infinity, maxHeight: 360)
                .accessibilityLabel("Screenshot from the clip")
                .accessibilityIdentifier("sync.preview.image")
        } else {
            VStack(spacing: Spacing.s) {
                Image(systemName: "photo")
                    .font(.system(size: 28, weight: .bold))
                Text("No picture")
                    .font(.deckCallout)
            }
            .foregroundStyle(Theme.inkSoft)
            .frame(maxWidth: .infinity, minHeight: 120)
            .background(Theme.controlFill, in: shape)
            .overlay { shape.strokeBorder(Theme.hairline, lineWidth: 1) }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("sync.preview.noImage")
        }
    }

    private var audioRow: some View {
        HStack(spacing: Spacing.m) {
            Button(action: playClip) {
                Label("Play clip", systemImage: "play.fill")
            }
            .buttonStyle(DeckPrimaryButtonStyle())
            .disabled(audioURL == nil)
            .accessibilityIdentifier("sync.preview.play")
            Spacer(minLength: Spacing.s)
            Text(audioURL == nil ? "No audio" : "\(TimeFormat.clock(card.startMs)) – \(TimeFormat.clock(card.endMs))")
                .font(.deckHeadline.monospacedDigit())
                .foregroundStyle(audioURL == nil ? Theme.inkSoft.opacity(0.7) : Theme.ink)
        }
        .padding(.horizontal, Spacing.xs)
    }

    /// One text field: its name and Anki target, then its value, or a box to change it while editing.
    private func fieldBlock(_ field: CardField, font: Font) -> some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            header(field)
            if isEditing {
                let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
                TextField(field.label, text: binding(for: field), axis: .vertical)
                    .font(font)
                    .lineLimit(field == .sentence ? 2...8 : 1...6)
                    .padding(Spacing.m)
                    .background(Theme.shell, in: shape)
                    .overlay { shape.strokeBorder(Theme.hairline, lineWidth: 1) }
                    .accessibilityIdentifier("sync.edit.\(field.rawValue)")
                    .transition(.opacity)
            } else {
                let text = card.fields[field.rawValue] ?? ""
                Text(text.isEmpty ? "Empty" : text)
                    .font(font)
                    .foregroundStyle(text.isEmpty ? Theme.inkSoft.opacity(0.6) : Theme.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, Spacing.xs)
                    .textSelection(.enabled)
                    .accessibilityIdentifier("sync.preview.\(field.rawValue)")
                    .transition(.opacity)
            }
        }
    }

    /// The part's own name, and the Anki field it goes to (or that it goes nowhere).
    private func header(_ field: CardField) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            Text(field.label)
                .font(.deckCaption)
                .foregroundStyle(Theme.inkSoft)
            Spacer(minLength: Spacing.s)
            if let target = settings.anki.target(for: field) {
                Text(target)
                    .font(.deckCaption)
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .padding(.horizontal, Spacing.s)
                    .padding(.vertical, 2)
                    .background(Theme.accent.opacity(0.12), in: Capsule())
                    .accessibilityLabel("Anki field \(target)")
                    .accessibilityIdentifier("sync.preview.anki.\(field.rawValue)")
            } else {
                Text("not sent to Anki")
                    .font(.deckCaption)
                    .foregroundStyle(Theme.inkSoft.opacity(0.7))
                    .accessibilityIdentifier("sync.preview.anki.\(field.rawValue)")
            }
        }
        .padding(.horizontal, Spacing.xs)
    }

    private var statusNote: some View {
        Label {
            Text(noteText)
        } icon: {
            Image(systemName: card.status.icon)
                .foregroundStyle(card.status.tint)
        }
        .font(.deckCallout)
        .foregroundStyle(card.status == .failed ? Theme.danger : Theme.inkSoft)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Spacing.xs)
        .accessibilityIdentifier("sync.preview.status")
    }

    private var deleteButton: some View {
        Button { confirmingDelete = true } label: {
            Label("Delete card", systemImage: "trash")
                .font(.deckHeadline)
                .foregroundStyle(Theme.danger)
                .frame(maxWidth: .infinity, minHeight: 48)
        }
        .buttonStyle(DeckPressStyle(scale: 0.98, wash: 0.06))
        .accessibilityIdentifier("sync.preview.delete")
        .deleteConfirmation(isPresented: $confirmingDelete, sentence: card.fields[CardField.sentence.rawValue]) {
            onDelete()
            dismiss()
        }
    }

    private var noteText: String {
        switch card.status {
        case .pending: "Waiting to sync."
        case .synced: "Already in Anki. Edit it there."
        case .failed: "Failed: \(card.lastError ?? "it was not sent.")"
        case .duplicate: "Already in Anki. Saving a change sends it again."
        }
    }

    // MARK: Actions

    private func beginEditing() {
        values = Self.values(of: card)
        isEditing = true
    }

    private func save() {
        if card.applyEdit(values) {
            try? context.save()
            savedCount += 1
        }
        isEditing = false
    }

    private func playClip() {
        guard let audioURL else { return }
        audioPlayer = try? AVAudioPlayer(contentsOf: audioURL)
        audioPlayer?.play()
    }

    private func binding(for field: CardField) -> Binding<String> {
        Binding(get: { values[field] ?? "" }, set: { values[field] = $0 })
    }

    private static func values(of card: PendingCard) -> [CardField: String] {
        Dictionary(uniqueKeysWithValues: textFields.map { ($0, card.fields[$0.rawValue] ?? "") })
    }

    /// The card media file with this name, or nil when there is no name or the file is gone.
    private static func existingFile(_ name: String?) -> URL? {
        guard let name else { return nil }
        let url = FileStore.live.cardMediaURL(name)
        return FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) ? url : nil
    }
}
