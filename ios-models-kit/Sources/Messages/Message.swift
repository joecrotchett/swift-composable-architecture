//
//  Message.swift
//  ios-models-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import Foundation
import Tagged
import ComposableArchitecture

public struct Message: Equatable, Identifiable, Sendable {
    public typealias ID = Tagged<Self, UUID>

    public let id: ID
    public let text: String
    public let authorId: User.ID
    public let timestamp: Date
    public var tapbacks: [Tapback]

    /// The message this one replies to, if any. A flat parent reference (rather than nested
    /// children) keeps the thread a single ordered list and avoids recursive message trees.
    public let replyTo: Message.ID?

    public init(
        id: ID = .init(UUID()),
        text: String,
        authorId: User.ID,
        timestamp: Date = Date(),
        tapbacks: [Tapback] = [],
        replyTo: Message.ID? = nil
    ) {
        self.id = id
        self.text = text
        self.authorId = authorId
        self.timestamp = timestamp
        self.tapbacks = tapbacks
        self.replyTo = replyTo
    }
}

// MARK: - Mock Data
//
// Mocks are exposed as named fixtures (alicesGreeting, bobsYep, bobsPush, charlieReview,
// charlieGreatWork) under a `mocks` namespace, plus edge-case fixtures (longParent, longReply)
// and a `thread` aggregate. Naming each fixture keeps call sites readable and prevents
// reordering from silently breaking a test.
//
public extension Message {
    enum mocks {
        // MARK: Seeded demo thread

        public static let alicesGreeting = Message(
            text: "Hey team! Ready for standup?",
            authorId: User.mocks.alice.id,
            timestamp: Date().addingTimeInterval(-1200),
            tapbacks: [
                Tapback(emoji: "🎉", userId: User.mocks.charlie.id),
                Tapback(emoji: "👍", userId: User.mocks.bob.id)
            ]
        )

        /// Bob's reply to `alicesGreeting`. Seeds the demo thread so the reply UX is visible on load.
        public static let bobsYep = Message(
            text: "Yep — joining in 2.",
            authorId: User.mocks.bob.id,
            timestamp: Date().addingTimeInterval(-1140),
            replyTo: alicesGreeting.id
        )

        public static let bobsPush = Message(
            text: "Just pushed the latest changes to the feature branch",
            authorId: User.mocks.bob.id,
            timestamp: Date().addingTimeInterval(-900)
        )

        /// Charlie's reply to `bobsPush`. Seeds the demo thread so the reply UX is visible on load.
        public static let charlieReview = Message(
            text: "Nice — I'll pull and review now.",
            authorId: User.mocks.charlie.id,
            timestamp: Date().addingTimeInterval(-840),
            replyTo: bobsPush.id
        )

        /// Charlie's standalone (non-reply) shoutout, with a heart tapback from Alice.
        public static let charlieGreatWork = Message(
            text: "Great work on the code review! 🚀",
            authorId: User.mocks.charlie.id,
            timestamp: Date().addingTimeInterval(-600),
            tapbacks: [
                Tapback(emoji: "❤️", userId: User.mocks.alice.id)
            ]
        )

        // MARK: Edge-case fixtures (not part of the seeded thread)

        /// Multi-sentence parent for verifying that both the in-bubble quoted snippet
        /// and the reply preview pill truncate the parent text to a single line.
        /// Authored by `User.mocks.longNamed` so the same fixture also exercises
        /// long display-name truncation in the snippet header.
        public static let longParent = Message(
            text: "Hey team! I just finished a deep refactor of the synchronization layer and wanted to walk through the changes before we ship them. The TL;DR is that we now batch fetches every 5 seconds and the latency dropped 60%, but there are a couple of edge cases around cancellation we should review together.",
            authorId: User.mocks.longNamed.id,
            timestamp: Date().addingTimeInterval(-1800)
        )

        /// Substantive reply to `longParent`, used to verify that long reply bodies
        /// render correctly alongside a long quoted snippet without breaking the bubble layout.
        public static let longReply = Message(
            text: "Wow, that's a substantial improvement. Let's review tomorrow morning at the standup so we can make sure everyone is aligned on the cancellation edge cases.",
            authorId: User.mocks.bob.id,
            timestamp: Date().addingTimeInterval(-1500),
            replyTo: longParent.id
        )

        // MARK: Aggregates

        /// The seeded demo thread used by `ChatClient.fetchMessages` and previews.
        public static let thread: [Message] = [
            alicesGreeting,
            bobsYep,
            bobsPush,
            charlieReview,
            charlieGreatWork
        ]
    }

    /// Canonical singular mock, used by previews that just need any Message.
    static let mock = mocks.alicesGreeting
}
