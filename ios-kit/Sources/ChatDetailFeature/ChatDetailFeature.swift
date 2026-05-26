//
//  ChatDetailFeature.swift
//  ios-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import ComposableArchitecture
import SwiftUI
import iOSModelsKit
import MessageFeature
import ChatClient
import UserClient

@Reducer
public struct ChatDetailFeature: Sendable {
    public init() {}

    @ObservableState
    public struct State: Equatable {
        let chatThread: ChatThread
        var messages: IdentifiedArrayOf<Message> = []
        var isLoading = false
        var messageText = ""

        /// The single source of truth for which message is being replied to.
        /// Set by tapping a row's reply arrow; cleared on cancel/send. The per-row
        /// `isReplyTarget` flags on `MessageFeature.State` are the denormalized view of this value.
        var replyingToId: Message.ID?

        /// The binding `MessageListView` uses to scroll the list programmatically
        /// (drives the `.scrollPosition(id:anchor:)` modifier further down).
        var scrolledMessageId: Message.ID?

        /// The viewing user, injected by AppFeature when a thread opens and refreshed
        /// when Profile saves, so the avatar in chat tracks profile edits without a re-fetch.
        public var currentUser: User?

        // Child states
        var messageRows: IdentifiedArrayOf<MessageFeature.State> = []

        public init(chatThread: ChatThread, currentUser: User? = nil) {
            self.chatThread = chatThread
            self.currentUser = currentUser
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case onAppear
        case messagesResponse(Result<[Message], Error>)
        case sendMessage
        case messageRow(IdentifiedActionOf<MessageFeature>)
        case dismiss
        /// Triggered by the X-button on the reply preview pill. Tapping the same reply
        /// arrow again is handled by the `.messageRow(.replyTapped)` branch further down.
        case cancelReply
    }

    @Dependency(\.chatClient) var chatClient
    @Dependency(\.userClient) var userClient
    @Dependency(\.dismiss) var dismiss
    // Inject the UUID and date dependencies so sent messages get deterministic IDs and
    // timestamps, which lets tests assert against controlled values.
    @Dependency(\.uuid) var uuid
    @Dependency(\.date) var date

    public var body: some ReducerOf<Self> {
        BindingReducer()

        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .onAppear:
                state.isLoading = true
                return .run { [threadId = state.chatThread.id] send in
                    await send(.messagesResponse(
                        Result { try await chatClient.fetchMessages(threadId) }
                    ))
                }

            case let .messagesResponse(.success(messages)):
                state.isLoading = false
                state.messages = IdentifiedArray(uniqueElements: messages)

                let currentUserId = userClient.currentUserId()

                // `message.replyTo` is just an ID pointing at the parent — it doesn't carry the
                // parent's author or text. Build an id→Message dictionary once so each row can
                // resolve its parent in O(1), keeping the load step at O(N) instead of O(N²).
                let messagesById = Dictionary(
                    uniqueKeysWithValues: messages.map { ($0.id, $0) }
                )
                state.messageRows = IdentifiedArray(
                    uniqueElements: messages.map { message in
                        MessageFeature.State(
                            message: message,
                            currentUserId: currentUserId,
                            repliedTo: message.replyTo.flatMap { messagesById[$0] }
                        )
                    }
                )
                return .none

            case .messagesResponse(.failure):
                state.isLoading = false
                // TODO: Handle error
                return .none

            case .sendMessage:
                guard !state.messageText.isEmpty else { return .none }

                let currentUserId = userClient.currentUserId()
                let replyToId = state.replyingToId
                let parentMessage = replyToId.flatMap { state.messages[id: $0] }

                let newMessage = Message(
                    id: .init(uuid()),
                    text: state.messageText,
                    authorId: currentUserId,
                    timestamp: date.now,
                    replyTo: replyToId
                )

                // Insert the new message into the thread so replies stay grouped
                // under their parent: right after the latest sibling reply (same
                // `replyTo`), or right after the parent itself if there are no
                // sibling replies yet, or at the end for top-level messages.
                let insertionIndex: Int = {
                    if let replyToId,
                       let lastSiblingIndex = state.messages.lastIndex(where: { $0.replyTo == replyToId }) {
                        return state.messages.index(after: lastSiblingIndex)
                    }
                    if let replyToId,
                       let parentIndex = state.messages.index(id: replyToId) {
                        return state.messages.index(after: parentIndex)
                    }
                    return state.messages.endIndex
                }()

                state.messages.insert(newMessage, at: insertionIndex)
                state.messageRows.insert(
                    MessageFeature.State(
                        message: newMessage,
                        currentUserId: currentUserId,
                        repliedTo: parentMessage,
                        flashTrigger: 1
                    ),
                    at: insertionIndex
                )
                state.messageText = ""

                if let oldTargetId = state.replyingToId {
                    state.messageRows[id: oldTargetId]?.isReplyTarget = false
                }
                state.replyingToId = nil

                return .run { [threadId = state.chatThread.id, message = newMessage] _ in
                    try await chatClient.sendMessage(message, threadId)
                }

            // Clears the active reply target's highlight flag and resets the reply state.
            case .cancelReply:
                guard let id = state.replyingToId else { return .none }
                state.messageRows[id: id]?.isReplyTarget = false
                state.replyingToId = nil
                return .none

            // Owns the "which row is highlighted" policy: re-tapping the same row toggles off;
            // tapping a different row transfers the highlight, clearing the previous row's flag first.
            case let .messageRow(.element(id: rowId, action: .replyTapped)):
                if state.replyingToId == rowId {
                    state.messageRows[id: rowId]?.isReplyTarget = false
                    state.replyingToId = nil
                } else {
                    if let prevId = state.replyingToId {
                        state.messageRows[id: prevId]?.isReplyTarget = false
                    }
                    state.replyingToId = rowId
                    state.messageRows[id: rowId]?.isReplyTarget = true
                }
                return .none

            // Drives two view derivations from one action: sets `scrolledMessageId` (the scroll
            // position binding scrolls the list) and bumps the parent row's `flashTrigger` so the
            // landing message flashes.
            case let .messageRow(.element(id: rowId, action: .quotedSnippetTapped)):
                guard
                    let parentId = state.messages[id: rowId]?.replyTo,
                    state.messages[id: parentId] != nil
                else {
                    return .none
                }

                state.scrolledMessageId = parentId
                state.messageRows[id: parentId]?.triggerFlash()
                return .none

            case .messageRow:
                // Other child actions (tapbackToggled) are handled by the leaf reducer.
                return .none

            case .dismiss:
                return .run { _ in
                    await dismiss()
                }
            }
        }
        .forEach(\.messageRows, action: \.messageRow) {
            MessageFeature()
        }
    }
}

// MARK: - Views

public struct ChatDetailView: View {
    @Bindable var store: StoreOf<ChatDetailFeature>
    @Dependency(\.userClient) var userClient

    public init(store: StoreOf<ChatDetailFeature>) {
        self.store = store
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                MessageListView(store: store, users: resolvedUsers)

                Divider()

                // ReplyPreviewBar appears above the input when a reply target is active.
                if store.replyingToId != nil {
                    ReplyPreviewBar(
                        targetAuthorName: replyTargetName,
                        targetText: replyTargetText
                    ) {
                        store.send(.cancelReply)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                ComposeBar(store: store, placeholder: composePlaceholder)
            }
            // Drives the slide-in/out of the ReplyPreviewBar when the reply target changes.
            .animation(.easeInOut(duration: 0.2), value: store.replyingToId)
            .navigationTitle(store.chatThread.displayTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        store.send(.dismiss)
                    }
                }
            }
            .onAppear {
                store.send(.onAppear)
            }
        }
    }

    /// Overlay the freshest "you" onto the cached users dict so chat shows the
    /// latest avatar/name without re-fetching anything.
    private var resolvedUsers: [User.ID: User] {
        var users = userClient.cachedUsers()
        if let me = store.currentUser {
            users[me.id] = me
        }
        return users
    }

    private var composePlaceholder: String {
        guard store.replyingToId != nil else { return "Message" }
        return "Reply to \(replyTargetName)"
    }

    private var replyTargetName: String {
        guard
            let id = store.replyingToId,
            let target = store.messages[id: id]
        else { return "Unknown" }
        return resolvedUsers[target.authorId]?.displayName ?? "Unknown"
    }

    private var replyTargetText: String {
        guard
            let id = store.replyingToId,
            let target = store.messages[id: id]
        else { return "" }
        return target.text
    }
}

// MARK: - Message List

// `.defaultScrollAnchor(.bottom)` lands a freshly-loaded chat on the most recent message;
// `.scrollPosition(id:anchor:)` lets the reducer drive the scroll position programmatically
// (used by the snippet-tap-to-jump flow); `.animation(...)` makes the scroll glide instead of
// snap. The `.id(messageStore.id)` on each row is what the scroll-position lookup matches against.
struct MessageListView: View {
    @Bindable var store: StoreOf<ChatDetailFeature>
    let users: [User.ID: User]

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 4) {
                if store.isLoading {
                    ProgressView()
                } else {
                    ForEach(
                        Array(store.scope(state: \.messageRows, action: \.messageRow))
                    ) { messageStore in
                        MessageView(store: messageStore, users: users)
                            .id(messageStore.id)
                    }
                }
            }
            .padding()
        }
        .defaultScrollAnchor(.bottom)
        .scrollPosition(id: $store.scrolledMessageId, anchor: .center)
        .animation(.easeInOut(duration: 0.35), value: store.scrolledMessageId)
    }
}

// MARK: - Compose Bar

// Takes a `placeholder` so ChatDetailView can show "Reply to {Name}" when a reply target is active.
struct ComposeBar: View {
    @Bindable var store: StoreOf<ChatDetailFeature>
    let placeholder: String

    var body: some View {
        HStack(spacing: 12) {
            TextField(placeholder, text: $store.messageText, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...5)
                .onSubmit {
                    store.send(.sendMessage)
                }

            Button("Send", systemImage: "paperplane.fill") {
                store.send(.sendMessage)
            }
            .labelStyle(.iconOnly)
            .foregroundStyle(store.messageText.isEmpty ? Color.gray : Color.blue)
            .disabled(store.messageText.isEmpty)
        }
        .padding()
    }
}

// MARK: - Reply Preview Bar

// Pill that appears above the input when a reply target is active — shows "Replying to {Name}",
// a one-line preview of the target text, and an X button to cancel. Visual matches the in-bubble
// quoted snippet (blue stripe on the leading edge, blue author name, secondary text).
struct ReplyPreviewBar: View {
    let targetAuthorName: String
    let targetText: String
    let onCancel: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Replying to \(targetAuthorName)")
                    .font(.subheadline)
                    .bold()
                    .foregroundStyle(.blue)

                Text(targetText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Button("Cancel reply", systemImage: "xmark", action: onCancel)
                .labelStyle(.iconOnly)
                .font(.callout)
                .foregroundStyle(.secondary)
                .padding(6)
                .background(Color.gray.opacity(0.25))
                .clipShape(.circle)
        }
        .padding(.vertical, 10)
        .padding(.leading, 13)
        .padding(.trailing, 10)
        .background(Color.blue.opacity(0.08))
        .overlay(alignment: .leading) {
            Rectangle()
                .fill(Color.blue)
                .frame(width: 3)
        }
        .clipShape(.rect(cornerRadius: 14))
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }
}

// MARK: - Previews

#Preview("Loaded with seeded replies") {
    ChatDetailView(
        store: Store(
            initialState: ChatDetailFeature.State(
                chatThread: .mocks.dm
            )
        ) {
            ChatDetailFeature()
                .dependency(\.chatClient, .previewValue)
                .dependency(\.userClient, .previewValue)
        }
    )
}

#Preview("Loading") {
    ChatDetailView(
        store: Store(
            initialState: ChatDetailFeature.State(
                chatThread: .mocks.dm
            )
        ) {
            ChatDetailFeature()
                .dependency(\.chatClient, ChatClient(
                    fetchChatThreads: { [] },
                    fetchMessages: { _ in
                        try await Task.sleep(for: .seconds(60))
                        return []
                    },
                    sendMessage: { _, _ in },
                    markAsRead: { _ in }
                ))
                .dependency(\.userClient, .previewValue)
        }
    )
}

#Preview("Empty thread") {
    ChatDetailView(
        store: Store(
            initialState: ChatDetailFeature.State(
                chatThread: .mocks.dm
            )
        ) {
            ChatDetailFeature()
                .dependency(\.chatClient, .empty)
                .dependency(\.userClient, .previewValue)
        }
    )
}

#Preview("Reply target active") {
    let messages = Message.mocks.thread
    let targetId = Message.mocks.bobsPush.id
    let currentUserId = User.mocks.alice.id

    var initial = ChatDetailFeature.State(chatThread: .mocks.dm)
    initial.messages = IdentifiedArray(uniqueElements: messages)
    initial.messageRows = IdentifiedArray(uniqueElements: messages.map { message in
        MessageFeature.State(
            message: message,
            currentUserId: currentUserId,
            repliedTo: message.replyTo.flatMap { id in
                messages.first(where: { $0.id == id })
            },
            isReplyTarget: message.id == targetId
        )
    })
    initial.replyingToId = targetId

    return ChatDetailView(
        store: Store(initialState: initial) {
            ChatDetailFeature()
                .dependency(\.chatClient, .previewValue)
                .dependency(\.userClient, .previewValue)
        }
    )
}

#Preview("Long names & long messages") {
    let messages = [Message.mocks.longParent, Message.mocks.longReply]
    let users: [User.ID: User] = [
        User.mocks.longNamed.id: User.mocks.longNamed,
        User.mocks.bob.id: User.mocks.bob
    ]
    let currentUserId = User.mocks.bob.id

    var initial = ChatDetailFeature.State(chatThread: .mocks.dm)
    initial.messages = IdentifiedArray(uniqueElements: messages)
    initial.messageRows = IdentifiedArray(uniqueElements: messages.map { message in
        MessageFeature.State(
            message: message,
            currentUserId: currentUserId,
            repliedTo: message.replyTo.flatMap { id in
                messages.first(where: { $0.id == id })
            }
        )
    })
    initial.replyingToId = Message.mocks.longParent.id

    return ChatDetailView(
        store: Store(initialState: initial) {
            ChatDetailFeature()
                .dependency(\.chatClient, .previewValue)
                .dependency(\.userClient, ChatDetailFeature_LongNamesUserClient(users: users, currentUserId: currentUserId))
        }
    )
}

#Preview("Dark Mode — Loaded") {
    ChatDetailView(
        store: Store(
            initialState: ChatDetailFeature.State(
                chatThread: .mocks.dm
            )
        ) {
            ChatDetailFeature()
                .dependency(\.chatClient, .previewValue)
                .dependency(\.userClient, .previewValue)
        }
    )
    .preferredColorScheme(.dark)
}

#Preview("Reply preview bar — short") {
    VStack {
        Spacer()
        ReplyPreviewBar(
            targetAuthorName: User.mocks.bob.displayName,
            targetText: Message.mocks.bobsYep.text
        ) {}
    }
    .padding(.bottom, 80)
}

#Preview("Reply preview bar — long (truncated)") {
    VStack {
        Spacer()
        ReplyPreviewBar(
            targetAuthorName: User.mocks.bob.displayName,
            targetText: Message.mocks.longParent.text
        ) {}
    }
    .padding(.bottom, 80)
}

#Preview("Reply preview bar — long author name") {
    VStack {
        Spacer()
        ReplyPreviewBar(
            targetAuthorName: User.mocks.longNamed.displayName,
            targetText: Message.mocks.bobsYep.text
        ) {}
    }
    .padding(.bottom, 80)
}

#Preview("Reply preview bar — Dark Mode") {
    VStack {
        Spacer()
        ReplyPreviewBar(
            targetAuthorName: User.mocks.bob.displayName,
            targetText: Message.mocks.bobsYep.text
        ) {}
    }
    .padding(.bottom, 80)
    .preferredColorScheme(.dark)
}

// Helper for the "Long names" preview that overrides cachedUsers with a custom map.
private func ChatDetailFeature_LongNamesUserClient(
    users: [User.ID: User],
    currentUserId: User.ID
) -> UserClient {
    UserClient(
        currentUserId: { currentUserId },
        currentUser: { users[currentUserId] ?? User.mocks.alice },
        fetchUser: { id in users[id] ?? User.mocks.alice },
        fetchUsers: { ids in ids.compactMap { users[$0] } },
        updateProfile: { _ in },
        cachedUsers: { users }
    )
}
