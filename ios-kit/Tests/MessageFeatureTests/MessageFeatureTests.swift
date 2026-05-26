//
//  MessageFeatureTests.swift
//  ios-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import ComposableArchitecture
import Foundation
import iOSModelsKit
@testable import MessageFeature
import Testing

@MainActor
struct MessageFeatureTests {

    // MARK: - States

    @Test("Given a message with no parent, when state is initialized, then reply target is false and flash trigger is zero")
    func defaultFlagsForNonReply() {
        let state = MessageFeature.State(
            message: Message.mock,
            currentUserId: User.mocks.alice.id
        )

        #expect(state.repliedTo == nil)
        #expect(state.isReplyTarget == false)
        #expect(state.flashTrigger == 0)
    }

    @Test("Given a parent message, when state is initialized with repliedTo, then the parent is exposed")
    func parentIsExposedWhenSet() {
        let parent = Message.mocks.alicesGreeting
        let reply = Message(
            text: "ok",
            authorId: User.mocks.bob.id,
            replyTo: parent.id
        )

        let state = MessageFeature.State(
            message: reply,
            currentUserId: User.mocks.bob.id,
            repliedTo: parent
        )

        #expect(state.repliedTo == parent)
        #expect(state.message.replyTo == parent.id)
    }

    // MARK: - Interactions

    @Test("Given a message with no tapbacks, when current user toggles 👍, then a single tapback by the current user is appended")
    func tapbackAddedFromEmpty() async {
        let userId = User.mocks.alice.id
        let store = TestStore(
            initialState: MessageFeature.State(
                message: Message(text: "hi", authorId: userId),
                currentUserId: userId
            )
        ) {
            MessageFeature()
        } withDependencies: {
            $0.uuid = .incrementing
        }

        await store.send(.tapbackToggled(emoji: "👍")) {
            $0.message.tapbacks = [
                Tapback(
                    id: .init(UUID(uuidString: "00000000-0000-0000-0000-000000000000")!),
                    emoji: "👍",
                    userId: userId
                )
            ]
        }
    }

    @Test("Given the current user already tapped 👍, when they toggle 👍 again, then their tapback is removed")
    func tapbackRemovedWhenPresent() async {
        let userId = User.mocks.alice.id
        let existing = Tapback(emoji: "👍", userId: userId)

        let store = TestStore(
            initialState: MessageFeature.State(
                message: Message(text: "hi", authorId: userId, tapbacks: [existing]),
                currentUserId: userId
            )
        ) {
            MessageFeature()
        } withDependencies: {
            $0.uuid = .incrementing
        }

        await store.send(.tapbackToggled(emoji: "👍")) {
            $0.message.tapbacks = []
        }
    }

    @Test("Given the current user already tapped 👍, when they toggle 🎉, then 🎉 is added without affecting 👍")
    func differentEmojiAddedAlongsideExisting() async {
        let userId = User.mocks.alice.id
        let existing = Tapback(emoji: "👍", userId: userId)

        let store = TestStore(
            initialState: MessageFeature.State(
                message: Message(text: "hi", authorId: userId, tapbacks: [existing]),
                currentUserId: userId
            )
        ) {
            MessageFeature()
        } withDependencies: {
            $0.uuid = .incrementing
        }

        await store.send(.tapbackToggled(emoji: "🎉")) {
            $0.message.tapbacks = [
                existing,
                Tapback(
                    id: .init(UUID(uuidString: "00000000-0000-0000-0000-000000000000")!),
                    emoji: "🎉",
                    userId: userId
                )
            ]
        }
    }

    @Test("Given another user already tapped 👍, when current user toggles 👍, then the other user's tapback is preserved and a new one is added for the current user")
    func sameEmojiByDifferentUserPreservesExisting() async {
        let me = User.mocks.alice.id
        let other = User.mocks.bob.id
        let existing = Tapback(emoji: "👍", userId: other)

        let store = TestStore(
            initialState: MessageFeature.State(
                message: Message(text: "hi", authorId: me, tapbacks: [existing]),
                currentUserId: me
            )
        ) {
            MessageFeature()
        } withDependencies: {
            $0.uuid = .incrementing
        }

        await store.send(.tapbackToggled(emoji: "👍")) {
            $0.message.tapbacks = [
                existing,
                Tapback(
                    id: .init(UUID(uuidString: "00000000-0000-0000-0000-000000000000")!),
                    emoji: "👍",
                    userId: me
                )
            ]
        }
    }

    @Test("Given a leaf message, when replyTapped is sent, then no local state changes (parent owns the policy)")
    func replyTappedIsLeafNoOp() async {
        let store = TestStore(
            initialState: MessageFeature.State(
                message: Message.mock,
                currentUserId: User.mocks.alice.id
            )
        ) {
            MessageFeature()
        }

        await store.send(.replyTapped)
    }

    @Test("Given a leaf message, when quotedSnippetTapped is sent, then no local state changes (parent owns scroll/flash)")
    func quotedSnippetTappedIsLeafNoOp() async {
        let parent = Message.mocks.alicesGreeting
        let reply = Message(text: "ok", authorId: User.mocks.bob.id, replyTo: parent.id)

        let store = TestStore(
            initialState: MessageFeature.State(
                message: reply,
                currentUserId: User.mocks.bob.id,
                repliedTo: parent
            )
        ) {
            MessageFeature()
        }

        await store.send(.quotedSnippetTapped)
    }
}
