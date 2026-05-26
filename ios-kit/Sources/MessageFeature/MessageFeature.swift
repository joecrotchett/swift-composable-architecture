//
//  MessageFeature.swift
//  ios-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import ComposableArchitecture
import SwiftUI
import iOSModelsKit
import Tagged

@Reducer
public struct MessageFeature {
    public init() {}

    @ObservableState
    public struct State: Equatable, Identifiable {
        public var message: Message
        public var currentUserId: User.ID
        public var availableTapbacks = ["❤️", "👍", "👎", "😂", "🎉", "🔥"]

        public var id: Message.ID {
            message.id
        }

        /// The parent message, resolved by ChatDetailFeature on load.
        public var repliedTo: Message?
        /// The soft-blue highlight on a row the user is currently composing a reply to.
        public var isReplyTarget: Bool
        /// Counter that drives the on-arrival and scroll-and-flash animation.
        public var flashTrigger: Int

        public init(
            message: Message,
            currentUserId: User.ID,
            repliedTo: Message? = nil,
            isReplyTarget: Bool = false,
            flashTrigger: Int = 0
        ) {
            self.message = message
            self.currentUserId = currentUserId
            self.repliedTo = repliedTo
            self.isReplyTarget = isReplyTarget
            self.flashTrigger = flashTrigger
        }

        /// Bumps the flash counter so `flashOnTrigger` re-fires its animation, even when the
        /// same row is targeted twice in a row.
        public mutating func triggerFlash() {
            // `&+=` overflow-wraps so the counter can never crash on a theoretical extreme run.
            flashTrigger &+= 1
        }
    }

    public enum Action {
        case tapbackToggled(emoji: String)
        case replyTapped
        /// Tapping a quoted snippet bubbles up to ChatDetailFeature, which decides where to
        /// scroll and what to flash.
        case quotedSnippetTapped
    }

    // Used in tapbackToggled to give a new Tapback a deterministic ID via the dependency container.
    @Dependency(\.uuid) var uuid

    public var body: some ReducerOf<Self> {
        Reduce { state, action in
            switch action {
            case let .tapbackToggled(emoji):
                if let index = state.message.tapbacks.firstIndex(where: {
                    $0.userId == state.currentUserId && $0.emoji == emoji
                }) {
                    state.message.tapbacks.remove(at: index)
                } else {
                    let tapback = Tapback(
                        id: .init(uuid()),
                        emoji: emoji,
                        userId: state.currentUserId
                    )
                    state.message.tapbacks.append(tapback)
                }
                return .none

            // Both leaf actions bubble up to ChatDetailFeature, which owns the policy of who gets
            // highlighted, what scrolls, and what flashes. The leaf reducer doesn't act.
            case .replyTapped, .quotedSnippetTapped:
                return .none
            }
        }
    }
}

// MARK: - Views

public struct MessageView: View {
    @Bindable var store: StoreOf<MessageFeature>
    let users: [User.ID: User]

    public init(store: StoreOf<MessageFeature>, users: [User.ID: User] = [:]) {
        self.store = store
        self.users = users
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            MessageHeaderRow(
                message: store.message,
                isCurrentUser: store.message.authorId == store.currentUserId,
                author: users[store.message.authorId]
            )

            MessageBubble(
                message: store.message,
                repliedTo: store.repliedTo,
                parentAuthorName: store.repliedTo
                    .flatMap { users[$0.authorId]?.displayName },
                isReplyTarget: store.isReplyTarget,
                flashTrigger: store.flashTrigger,
                onSnippetTap: { store.send(.quotedSnippetTapped) }
            )

            if !store.message.tapbacks.isEmpty {
                TapbacksRow(
                    groups: groupedTapbacks(),
                    currentUserId: store.currentUserId,
                    users: users
                ) { emoji in
                    store.send(.tapbackToggled(emoji: emoji))
                }
            }

            MessageActionRow(
                availableTapbacks: store.availableTapbacks,
                onTapback: { store.send(.tapbackToggled(emoji: $0)) },
                onReply: { store.send(.replyTapped) }
            )
        }
        .padding()
        // Reply rows are indented 40 pt from the leading edge so they visually nest under their parent.
        .padding(.leading, store.message.replyTo == nil ? 0 : 40)
    }

    private func groupedTapbacks() -> [TapbackGroup] {
        let grouped = Dictionary(grouping: store.message.tapbacks, by: { $0.emoji })
        return grouped
            .map { emoji, tapbacks in
                TapbackGroup(
                    id: emoji,
                    emoji: emoji,
                    count: tapbacks.count,
                    userIds: tapbacks.map(\.userId)
                )
            }
            .sorted { $0.emoji < $1.emoji }
    }
}

// MARK: - Header

struct MessageHeaderRow: View {
    let message: Message
    let isCurrentUser: Bool
    let author: User?

    var body: some View {
        HStack(spacing: 8) {
            MessageAvatar(user: author)
                .frame(width: 32, height: 32)
                .clipShape(.circle)

            VStack(alignment: .leading, spacing: 2) {
                Text(displayName)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text(message.timestamp, style: .time)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            if !isCurrentUser, let author, author.isOnline {
                Circle()
                    .fill(Color.green)
                    .frame(width: 8, height: 8)
            }
        }
    }

    private var displayName: String {
        if isCurrentUser {
            return "You"
        }
        return author?.displayName ?? "Unknown"
    }
}

/// Picks an avatar from whatever's available: image data first, then URL,
/// then a gray circle with initials. Same path for everyone; there's no
/// "current user" branch here. The "You" label is the only place perspective
/// shows up in the row.
struct MessageAvatar: View {
    let user: User?

    var body: some View {
        if let data = user?.avatarImageData, let image = UIImage(data: data) {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else if let url = user?.avatarURL {
            AsyncImage(url: url) { image in
                image
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } placeholder: {
                Circle()
                    .fill(Color.gray.opacity(0.3))
            }
        } else {
            Circle()
                .fill(Color.gray.opacity(0.3))
                .overlay {
                    if let initials = user?.initials, !initials.isEmpty {
                        Text(initials)
                            .font(.subheadline)
                            .bold()
                            .foregroundStyle(.white)
                    }
                }
        }
    }
}

// MARK: - Bubble

struct MessageBubble: View {
    let message: Message
    let repliedTo: Message?
    let parentAuthorName: String?
    let isReplyTarget: Bool
    let flashTrigger: Int
    let onSnippetTap: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let parent = repliedTo {
                QuotedSnippetView(
                    parent: parent,
                    parentAuthorName: parentAuthorName ?? "Unknown",
                    onTap: onSnippetTap
                )
            }

            Text(message.text)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.blue.opacity(0.10))
        }
        .clipShape(.rect(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .fill(highlightColor)
                .allowsHitTesting(false)
        }
        .flashOnTrigger(flashTrigger, in: .rect(cornerRadius: 16))
        .animation(.easeInOut(duration: 0.2), value: isReplyTarget)
    }

    private var highlightColor: Color {
        isReplyTarget ? Color.blue.opacity(0.18) : Color.clear
    }
}

// MARK: - Quoted Snippet

struct QuotedSnippetView: View {
    let parent: Message
    let parentAuthorName: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 2) {
                Text(parentAuthorName)
                    .font(.caption)
                    .bold()
                    .foregroundStyle(.blue)

                Text(parent.text)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(10)
            .padding(.leading, 3) // extra leading inset so content clears the 3 pt accent-stripe overlay
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.blue.opacity(0.18))
            .overlay(alignment: .leading) {
                Rectangle()
                    .fill(Color.blue)
                    .frame(width: 3)
            }
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Tapbacks

struct TapbackGroup: Identifiable {
    let id: String
    let emoji: String
    let count: Int
    let userIds: [User.ID]
}

struct TapbacksRow: View {
    let groups: [TapbackGroup]
    let currentUserId: User.ID
    let users: [User.ID: User]
    let onTap: (String) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(groups) { group in
                TapbackView(
                    emoji: group.emoji,
                    count: group.count,
                    isSelected: group.userIds.contains(currentUserId),
                    users: users,
                    userIds: group.userIds
                ) {
                    onTap(group.emoji)
                }
            }
        }
    }
}

struct TapbackView: View {
    let emoji: String
    let count: Int
    let isSelected: Bool
    let users: [User.ID: User]
    let userIds: [User.ID]
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 2) {
                Text(emoji)
                if count > 1 {
                    Text("\(count)")
                        .font(.caption2)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(isSelected ? Color.blue.opacity(0.2) : Color.gray.opacity(0.1))
            .clipShape(.rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .help(tapbackTooltip)
    }

    private var tapbackTooltip: String {
        userIds
            .compactMap { users[$0]?.displayName }
            .joined(separator: ", ")
    }
}

// MARK: - Action Row

struct MessageActionRow: View {
    let availableTapbacks: [String]
    let onTapback: (String) -> Void
    let onReply: () -> Void

    var body: some View {
        HStack(spacing: 16) {
            Menu {
                ForEach(availableTapbacks, id: \.self) { emoji in
                    Button(emoji) {
                        onTapback(emoji)
                    }
                }
            } label: {
                Image(systemName: "face.smiling")
                    .foregroundStyle(.secondary)
            }

            Button("Reply", systemImage: "arrowshape.turn.up.left", action: onReply)
                .labelStyle(.iconOnly)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .buttonStyle(.plain)
    }
}

// Keeping the flash timing in the view layer means the reducer never needs a Clock dependency
// for tests — reducer tests just assert the trigger integer incremented. The animation itself
// is covered by the "Flashing" preview.

// MARK: - Flash Modifier

extension View {
    /// Briefly tints with a blue overlay and fades to clear, re-firing whenever
    /// `trigger` changes or first appears non-zero. Pair with
    /// `MessageFeature.State.triggerFlash()` to fire from the reducer.
    fileprivate func flashOnTrigger<S: Shape>(_ trigger: Int, in shape: S) -> some View {
        modifier(FlashOnTriggerModifier(trigger: trigger, shape: shape))
    }
}

private struct FlashOnTriggerModifier<S: Shape>: ViewModifier {
    let trigger: Int
    let shape: S
    @State private var opacity: Double = 0

    func body(content: Content) -> some View {
        content
            .overlay {
                shape.fill(Color.blue.opacity(opacity)).allowsHitTesting(false)
            }
            .onChange(of: trigger, initial: true) { _, newValue in
                guard newValue > 0 else { return }
                opacity = 0.30
                withAnimation(.easeOut(duration: 0.6)) { opacity = 0 }
            }
    }
}

// MARK: - Previews

#Preview("Single Message") {
    MessageView(
        store: Store(
            initialState: MessageFeature.State(
                message: Message.mock,
                currentUserId: User.mocks.bob.id
            )
        ) {
            MessageFeature()
        },
        users: Dictionary(
            uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) }
        )
    )
}

#Preview("Message without Tapbacks") {
    MessageView(
        store: Store(
            initialState: MessageFeature.State(
                message: Message.mocks.bobsPush,
                currentUserId: User.mocks.alice.id
            )
        ) {
            MessageFeature()
        },
        users: Dictionary(
            uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) }
        )
    )
}

#Preview("Reply — Quoted Snippet (short)") {
    MessageView(
        store: Store(
            initialState: MessageFeature.State(
                message: Message.mocks.bobsYep,
                currentUserId: User.mocks.charlie.id,
                repliedTo: Message.mocks.alicesGreeting
            )
        ) {
            MessageFeature()
        },
        users: Dictionary(
            uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) }
        )
    )
}

#Preview("Reply — Long parent + long author name (snippet truncates)") {
    var users = Dictionary(uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) })
    users[User.mocks.longNamed.id] = User.mocks.longNamed
    return MessageView(
        store: Store(
            initialState: MessageFeature.State(
                message: Message.mocks.longReply,
                currentUserId: User.mocks.charlie.id,
                repliedTo: Message.mocks.longParent
            )
        ) {
            MessageFeature()
        },
        users: users
    )
}

#Preview("Reply Target Highlighted") {
    MessageView(
        store: Store(
            initialState: MessageFeature.State(
                message: Message.mocks.bobsPush,
                currentUserId: User.mocks.charlie.id,
                isReplyTarget: true
            )
        ) {
            MessageFeature()
        },
        users: Dictionary(
            uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) }
        )
    )
}

#Preview("Flashing") {
    MessageView(
        store: Store(
            initialState: MessageFeature.State(
                message: Message.mocks.alicesGreeting,
                currentUserId: User.mocks.charlie.id,
                flashTrigger: 1
            )
        ) {
            MessageFeature()
        },
        users: Dictionary(
            uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) }
        )
    )
}

#Preview("Current User — \"You\"") {
    // Alice (`User.mocks.alice`) is both the message author AND the current user,
    // so the header should render as "You" with a solid blue avatar.
    MessageView(
        store: Store(
            initialState: MessageFeature.State(
                message: Message.mocks.alicesGreeting,
                currentUserId: User.mocks.alice.id
            )
        ) {
            MessageFeature()
        },
        users: Dictionary(
            uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) }
        )
    )
}

// Demonstrates the flat `replyTo` thread model using `Message.mocks.thread` and the
// id-based parent lookup.
#Preview("Message with Replies (flat thread)") {
    ScrollView {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Message.mocks.thread) { message in
                MessageView(
                    store: Store(
                        initialState: MessageFeature.State(
                            message: message,
                            currentUserId: User.mocks.charlie.id,
                            repliedTo: message.replyTo.flatMap { id in
                                Message.mocks.thread.first(where: { $0.id == id })
                            }
                        )
                    ) {
                        MessageFeature()
                    },
                    users: Dictionary(
                        uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) }
                    )
                )
            }
        }
    }
}

#Preview("Message List") {
    ScrollView {
        VStack(spacing: 4) {
            ForEach(Message.mocks.thread) { message in
                MessageView(
                    store: Store(
                        initialState: MessageFeature.State(
                            message: message,
                            currentUserId: User.mocks.alice.id,
                            repliedTo: message.replyTo.flatMap { id in
                                Message.mocks.thread.first(where: { $0.id == id })
                            }
                        )
                    ) {
                        MessageFeature()
                    },
                    users: Dictionary(
                        uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) }
                    )
                )
            }
        }
        .padding()
    }
}

#Preview("Dark Mode") {
    MessageView(
        store: Store(
            initialState: MessageFeature.State(
                message: Message.mock,
                currentUserId: User.mocks.bob.id
            )
        ) {
            MessageFeature()
        },
        users: Dictionary(
            uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) }
        )
    )
    .preferredColorScheme(.dark)
}
