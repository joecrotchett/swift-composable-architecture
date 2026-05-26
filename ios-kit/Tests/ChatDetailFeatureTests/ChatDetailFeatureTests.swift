//
//  ChatDetailFeatureTests.swift
//  ios-kit
//
//  Created by Joe Crotchett on 2026-05-07.
//

import ChatClient
@testable import ChatDetailFeature
import ComposableArchitecture
import Foundation
import iOSModelsKit
@testable import MessageFeature
import Testing
import UserClient

@MainActor
struct ChatDetailFeatureTests {

    // MARK: - Helpers

    private static let fixedDate = Date(timeIntervalSinceReferenceDate: 0)
    private static let alice = User.mocks.alice
    private static let bob = User.mocks.bob
    private static let charlie = User.mocks.charlie

    private static func userClient(currentUser: User = alice) -> UserClient {
        UserClient(
            currentUserId: { currentUser.id },
            currentUser: { currentUser },
            fetchUser: { id in User.mocks.all.first { $0.id == id } ?? .mock },
            fetchUsers: { ids in User.mocks.all.filter { ids.contains($0.id) } },
            updateProfile: { _ in },
            cachedUsers: { Dictionary(uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) }) }
        )
    }

    private static func chatClient(messages: [Message] = []) -> ChatClient {
        ChatClient(
            fetchChatThreads: { [] },
            fetchMessages: { _ in messages },
            sendMessage: { _, _ in },
            markAsRead: { _ in }
        )
    }

    // MARK: - States

    @Test("Given a fresh state, when constructed for a chat thread, then all reply/scroll/flash fields default to nil/false")
    func initialStateDefaults() {
        let state = ChatDetailFeature.State(chatThread: .mocks.dm)

        #expect(state.messages.isEmpty)
        #expect(state.messageRows.isEmpty)
        #expect(state.replyingToId == nil)
        #expect(state.scrolledMessageId == nil)
        #expect(state.isLoading == false)
        #expect(state.messageText == "")
    }

    @Test("Given a chat thread, when onAppear is sent, then isLoading flips to true and a messages response is requested")
    func onAppearTriggersFetch() async {
        let store = TestStore(
            initialState: ChatDetailFeature.State(chatThread: .mocks.dm)
        ) {
            ChatDetailFeature()
        } withDependencies: {
            $0.chatClient = Self.chatClient(messages: [])
            $0.userClient = Self.userClient()
            $0.uuid = .incrementing
            $0.date = .constant(Self.fixedDate)
        }

        await store.send(.onAppear) {
            $0.isLoading = true
        }
        await store.receive(\.messagesResponse.success) {
            $0.isLoading = false
        }
    }

    @Test("Given messages with replyTo references, when messagesResponse succeeds, then each row's repliedTo resolves to its parent")
    func messagesResponseResolvesReplyParents() async {
        let messages = Message.mocks.thread
        let store = TestStore(
            initialState: ChatDetailFeature.State(chatThread: .mocks.dm)
        ) {
            ChatDetailFeature()
        } withDependencies: {
            $0.chatClient = Self.chatClient(messages: messages)
            $0.userClient = Self.userClient(currentUser: Self.alice)
            $0.uuid = .incrementing
            $0.date = .constant(Self.fixedDate)
        }

        await store.send(.messagesResponse(.success(messages))) { state in
            state.messages = IdentifiedArray(uniqueElements: messages)
            let byId = Dictionary(uniqueKeysWithValues: messages.map { ($0.id, $0) })
            state.messageRows = IdentifiedArray(
                uniqueElements: messages.map { msg in
                    MessageFeature.State(
                        message: msg,
                        currentUserId: Self.alice.id,
                        repliedTo: msg.replyTo.flatMap { byId[$0] }
                    )
                }
            )
        }

        // Spot-check: the second mock (Bob's "Yep — joining in 2.") has alicesGreeting as parent
        let bobsReply = store.state.messageRows[id: messages[1].id]
        #expect(bobsReply?.repliedTo?.id == Message.mocks.alicesGreeting.id)
    }

    // MARK: - Validation

    @Test("Given an empty compose field, when sendMessage is dispatched, then nothing happens")
    func sendMessageEmptyTextNoOp() async {
        let store = TestStore(
            initialState: ChatDetailFeature.State(chatThread: .mocks.dm)
        ) {
            ChatDetailFeature()
        } withDependencies: {
            $0.chatClient = Self.chatClient()
            $0.userClient = Self.userClient()
            $0.uuid = .incrementing
            $0.date = .constant(Self.fixedDate)
        }

        await store.send(.sendMessage)
    }

    @Test("Given no active reply target, when cancelReply is dispatched, then nothing happens")
    func cancelReplyWithoutTargetNoOp() async {
        let store = TestStore(
            initialState: ChatDetailFeature.State(chatThread: .mocks.dm)
        ) {
            ChatDetailFeature()
        } withDependencies: {
            $0.chatClient = Self.chatClient()
            $0.userClient = Self.userClient()
            $0.uuid = .incrementing
            $0.date = .constant(Self.fixedDate)
        }

        await store.send(.cancelReply)
    }

    // MARK: - Interactions

    @Test("Given no active target, when reply arrow is tapped on message A, then A becomes the target")
    func replyTappedSetsTarget() async {
        let messages = Message.mocks.thread
        let aId = messages[0].id

        let store = await loadedStore(messages: messages)

        await store.send(.messageRow(.element(id: aId, action: .replyTapped))) { state in
            state.replyingToId = aId
            state.messageRows[id: aId]?.isReplyTarget = true
        }
    }

    @Test("Given message A is the active target, when its reply arrow is tapped again, then the target clears")
    func replyTappedSameMessageToggles() async {
        let messages = Message.mocks.thread
        let aId = messages[0].id

        let store = await loadedStore(messages: messages)

        await store.send(.messageRow(.element(id: aId, action: .replyTapped))) { state in
            state.replyingToId = aId
            state.messageRows[id: aId]?.isReplyTarget = true
        }
        await store.send(.messageRow(.element(id: aId, action: .replyTapped))) { state in
            state.replyingToId = nil
            state.messageRows[id: aId]?.isReplyTarget = false
        }
    }

    @Test("Given message A is the target, when reply arrow on B is tapped, then the highlight transfers to B")
    func replyTappedTransfers() async {
        let messages = Message.mocks.thread
        let aId = messages[0].id
        let bId = messages[2].id

        let store = await loadedStore(messages: messages)

        await store.send(.messageRow(.element(id: aId, action: .replyTapped))) { state in
            state.replyingToId = aId
            state.messageRows[id: aId]?.isReplyTarget = true
        }
        await store.send(.messageRow(.element(id: bId, action: .replyTapped))) { state in
            state.replyingToId = bId
            state.messageRows[id: aId]?.isReplyTarget = false
            state.messageRows[id: bId]?.isReplyTarget = true
        }
    }

    @Test("Given message A is the target, when cancelReply is dispatched, then both replyingToId and A's highlight clear")
    func cancelReplyClearsTarget() async {
        let messages = Message.mocks.thread
        let aId = messages[0].id

        let store = await loadedStore(messages: messages)

        await store.send(.messageRow(.element(id: aId, action: .replyTapped))) { state in
            state.replyingToId = aId
            state.messageRows[id: aId]?.isReplyTarget = true
        }
        await store.send(.cancelReply) { state in
            state.replyingToId = nil
            state.messageRows[id: aId]?.isReplyTarget = false
        }
    }

    @Test("Given a target is set and text is composed, when sendMessage runs, then a reply is appended in the thread and the new row carries a bumped flash trigger")
    func sendMessageWhileReplyingFullSequence() async {
        let messages = Message.mocks.thread
        let parentId = messages[0].id // alicesGreeting

        let store = await loadedStore(
            messages: messages,
            extra: { state in
                state.messageText = "ok"
                state.replyingToId = parentId
                state.messageRows[id: parentId]?.isReplyTarget = true
            }
        )

        let expectedNewId = Message.ID(UUID(uuidString: "00000000-0000-0000-0000-000000000000")!)
        let parentMessage = messages[0]

        await store.send(.sendMessage) { state in
            let newMessage = Message(
                id: expectedNewId,
                text: "ok",
                authorId: Self.alice.id,
                timestamp: Self.fixedDate,
                replyTo: parentId
            )
            // alicesGreeting is at index 0; bobsYep (its existing reply) is at index 1.
            // The new reply lands at index 2, right after the latest sibling reply.
            state.messages.insert(newMessage, at: 2)
            state.messageRows.insert(
                MessageFeature.State(
                    message: newMessage,
                    currentUserId: Self.alice.id,
                    repliedTo: parentMessage,
                    flashTrigger: 1
                ),
                at: 2
            )
            state.messageText = ""
            state.replyingToId = nil
            state.messageRows[id: parentId]?.isReplyTarget = false
        }
    }

    @Test("Given a reply with a known parent, when its quoted snippet is tapped, then the parent is scrolled to and its flash trigger is bumped")
    func quotedSnippetTappedScrollsAndFlashes() async {
        let messages = Message.mocks.thread
        let bobReplyId = messages[1].id // Bob's reply to Alice
        let aliceParentId = Message.mocks.alicesGreeting.id

        let store = await loadedStore(messages: messages)

        await store.send(
            .messageRow(.element(id: bobReplyId, action: .quotedSnippetTapped))
        ) { state in
            state.scrolledMessageId = aliceParentId
            state.messageRows[id: aliceParentId]?.triggerFlash()
        }
    }

    @Test("Given two consecutive snippet taps on the same parent, when each fires, then the parent's flash trigger increments cumulatively (not just set to 1)")
    func sameParentSnippetTapsAccumulateFlashTrigger() async {
        // Catches a regression where someone might write `flashTrigger = 1` instead of
        // `+= 1`. The view's `onChange(of: flashTrigger)` only fires when the value
        // *changes*, so a non-incrementing trigger would silently drop the second flash.
        let messages = Message.mocks.thread
        let bobReplyId = messages[1].id
        let aliceParentId = Message.mocks.alicesGreeting.id

        let store = await loadedStore(messages: messages)

        await store.send(
            .messageRow(.element(id: bobReplyId, action: .quotedSnippetTapped))
        ) { state in
            state.scrolledMessageId = aliceParentId
            state.messageRows[id: aliceParentId]?.triggerFlash()
        }

        await store.send(
            .messageRow(.element(id: bobReplyId, action: .quotedSnippetTapped))
        ) { state in
            state.messageRows[id: aliceParentId]?.triggerFlash()
        }

        #expect(store.state.messageRows[id: aliceParentId]?.flashTrigger == 2)
    }

    @Test("Given no active reply target, when sendMessage runs with text, then a top-level message is appended and the new row carries a bumped flash trigger")
    func sendMessageWithoutActiveReply() async {
        let messages = Message.mocks.thread

        let store = await loadedStore(
            messages: messages,
            extra: { state in
                state.messageText = "hi"
            }
        )

        let expectedNewId = Message.ID(UUID(uuidString: "00000000-0000-0000-0000-000000000000")!)

        await store.send(.sendMessage) { state in
            let newMessage = Message(
                id: expectedNewId,
                text: "hi",
                authorId: Self.alice.id,
                timestamp: Self.fixedDate,
                replyTo: nil
            )
            state.messages.append(newMessage)
            state.messageRows.append(
                MessageFeature.State(
                    message: newMessage,
                    currentUserId: Self.alice.id,
                    repliedTo: nil,
                    flashTrigger: 1
                )
            )
            state.messageText = ""
        }
    }

    @Test("Given a parent with multiple existing replies, when sendMessage runs with that parent, then the new reply is inserted right after the latest sibling reply (not at the end of the chat)")
    func sendMessageInsertsAfterLastSibling() async {
        // Synthetic thread: parent + two replies + an unrelated trailing message.
        let parent = Message(
            text: "Parent",
            authorId: Self.bob.id,
            timestamp: Self.fixedDate
        )
        let reply1 = Message(
            text: "First reply",
            authorId: Self.charlie.id,
            timestamp: Self.fixedDate.addingTimeInterval(60),
            replyTo: parent.id
        )
        let reply2 = Message(
            text: "Second reply",
            authorId: Self.alice.id,
            timestamp: Self.fixedDate.addingTimeInterval(120),
            replyTo: parent.id
        )
        let trailing = Message(
            text: "Unrelated trailing",
            authorId: Self.bob.id,
            timestamp: Self.fixedDate.addingTimeInterval(180)
        )
        let messages = [parent, reply1, reply2, trailing]

        let store = await loadedStore(
            messages: messages,
            extra: { state in
                state.messageText = "third reply"
                state.replyingToId = parent.id
                state.messageRows[id: parent.id]?.isReplyTarget = true
            }
        )

        let expectedNewId = Message.ID(UUID(uuidString: "00000000-0000-0000-0000-000000000000")!)

        await store.send(.sendMessage) { state in
            let newMessage = Message(
                id: expectedNewId,
                text: "third reply",
                authorId: Self.alice.id,
                timestamp: Self.fixedDate,
                replyTo: parent.id
            )
            // parent at 0, reply1 at 1, reply2 at 2, trailing at 3.
            // New reply lands at index 3 (right after reply2), pushing trailing to 4.
            state.messages.insert(newMessage, at: 3)
            state.messageRows.insert(
                MessageFeature.State(
                    message: newMessage,
                    currentUserId: Self.alice.id,
                    repliedTo: parent,
                    flashTrigger: 1
                ),
                at: 3
            )
            state.messageText = ""
            state.replyingToId = nil
            state.messageRows[id: parent.id]?.isReplyTarget = false
        }

        // Confirm the structural invariant: new reply sits between reply2 and trailing.
        #expect(store.state.messages.map(\.id) == [parent.id, reply1.id, reply2.id, expectedNewId, trailing.id])
    }

    @Test("Given a parent with no existing replies, when sendMessage runs with that parent, then the new reply is inserted directly after the parent")
    func sendMessageInsertsAfterParentWhenNoSiblings() async {
        // Thread where the targeted parent has no sibling replies yet.
        let leadIn = Message(
            text: "Lead-in",
            authorId: Self.alice.id,
            timestamp: Self.fixedDate
        )
        let parent = Message(
            text: "Parent (no replies yet)",
            authorId: Self.bob.id,
            timestamp: Self.fixedDate.addingTimeInterval(60)
        )
        let trailing = Message(
            text: "Unrelated trailing",
            authorId: Self.charlie.id,
            timestamp: Self.fixedDate.addingTimeInterval(120)
        )
        let messages = [leadIn, parent, trailing]

        let store = await loadedStore(
            messages: messages,
            extra: { state in
                state.messageText = "first reply"
                state.replyingToId = parent.id
                state.messageRows[id: parent.id]?.isReplyTarget = true
            }
        )

        let expectedNewId = Message.ID(UUID(uuidString: "00000000-0000-0000-0000-000000000000")!)

        await store.send(.sendMessage) { state in
            let newMessage = Message(
                id: expectedNewId,
                text: "first reply",
                authorId: Self.alice.id,
                timestamp: Self.fixedDate,
                replyTo: parent.id
            )
            // leadIn at 0, parent at 1, trailing at 2.
            // New reply lands at index 2 (right after parent), pushing trailing to 3.
            state.messages.insert(newMessage, at: 2)
            state.messageRows.insert(
                MessageFeature.State(
                    message: newMessage,
                    currentUserId: Self.alice.id,
                    repliedTo: parent,
                    flashTrigger: 1
                ),
                at: 2
            )
            state.messageText = ""
            state.replyingToId = nil
            state.messageRows[id: parent.id]?.isReplyTarget = false
        }

        #expect(store.state.messages.map(\.id) == [leadIn.id, parent.id, expectedNewId, trailing.id])
    }

    // MARK: - Boundaries

    @Test("Given a reply whose replyTo points at a missing parent, when its snippet is tapped, then nothing happens")
    func quotedSnippetTappedWithMissingParentNoOp() async {
        // Build a single orphan reply whose replyTo references a non-existent parent.
        let orphan = Message(
            text: "no parent",
            authorId: Self.bob.id,
            replyTo: .init(UUID())
        )
        let store = await loadedStore(messages: [orphan])

        await store.send(.messageRow(.element(id: orphan.id, action: .quotedSnippetTapped)))
    }

    @Test("Given an empty messages response, when it succeeds, then messageRows is empty and reply/scroll/flash state is untouched")
    func messagesResponseEmpty() async {
        let store = TestStore(
            initialState: ChatDetailFeature.State(chatThread: .mocks.dm)
        ) {
            ChatDetailFeature()
        } withDependencies: {
            $0.chatClient = Self.chatClient(messages: [])
            $0.userClient = Self.userClient()
            $0.uuid = .incrementing
            $0.date = .constant(Self.fixedDate)
        }

        await store.send(.messagesResponse(.success([])))
    }

    @Test("Given two consecutive snippet taps on different parents, when each fires, then each target's flash trigger bumps and the scroll target updates")
    func rapidSnippetTapsBumpEachTargetAndUpdateScroll() async {
        // Construct a synthetic thread with two distinct reply→parent chains.
        let parentA = Message(text: "A parent", authorId: Self.alice.id)
        let parentB = Message(text: "B parent", authorId: Self.bob.id)
        let replyA = Message(text: "→ A", authorId: Self.bob.id, replyTo: parentA.id)
        let replyB = Message(text: "→ B", authorId: Self.charlie.id, replyTo: parentB.id)
        let messages = [parentA, parentB, replyA, replyB]

        let store = await loadedStore(messages: messages)

        await store.send(
            .messageRow(.element(id: replyA.id, action: .quotedSnippetTapped))
        ) { state in
            state.scrolledMessageId = parentA.id
            state.messageRows[id: parentA.id]?.triggerFlash()
        }

        await store.send(
            .messageRow(.element(id: replyB.id, action: .quotedSnippetTapped))
        ) { state in
            state.scrolledMessageId = parentB.id
            state.messageRows[id: parentB.id]?.triggerFlash()
        }
    }

    // MARK: - Errors

    @Test("Given a fetch failure, when messagesResponse is dispatched, then isLoading clears and reply/scroll/flash state is untouched")
    func messagesResponseFailureLeavesReplyStateAlone() async {
        struct FetchFailure: Error {}
        let store = TestStore(
            initialState: {
                var s = ChatDetailFeature.State(chatThread: .mocks.dm)
                s.isLoading = true
                s.replyingToId = nil
                return s
            }()
        ) {
            ChatDetailFeature()
        } withDependencies: {
            $0.chatClient = Self.chatClient(messages: [])
            $0.userClient = Self.userClient()
            $0.uuid = .incrementing
            $0.date = .constant(Self.fixedDate)
        }

        await store.send(.messagesResponse(.failure(FetchFailure()))) { state in
            state.isLoading = false
        }
    }

    // MARK: - Loaded-store helper

    /// Builds a TestStore preloaded with `messages` (as if `messagesResponse(.success)` had fired)
    /// with deterministic dependencies. `extra` lets a test seed additional state.
    private func loadedStore(
        messages: [Message],
        extra: (inout ChatDetailFeature.State) -> Void = { _ in }
    ) async -> TestStore<ChatDetailFeature.State, ChatDetailFeature.Action> {
        let byId = Dictionary(uniqueKeysWithValues: messages.map { ($0.id, $0) })

        var initial = ChatDetailFeature.State(chatThread: .mocks.dm)
        initial.messages = IdentifiedArray(uniqueElements: messages)
        initial.messageRows = IdentifiedArray(
            uniqueElements: messages.map { msg in
                MessageFeature.State(
                    message: msg,
                    currentUserId: Self.alice.id,
                    repliedTo: msg.replyTo.flatMap { byId[$0] }
                )
            }
        )
        extra(&initial)

        return TestStore(initialState: initial) {
            ChatDetailFeature()
        } withDependencies: {
            $0.chatClient = Self.chatClient(messages: messages)
            $0.userClient = Self.userClient(currentUser: Self.alice)
            $0.uuid = .incrementing
            $0.date = .constant(Self.fixedDate)
        }
    }
}

