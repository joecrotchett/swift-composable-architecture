//
//  ChatThread.swift
//  ios-models-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import Foundation
import Tagged
import ComposableArchitecture

public struct ChatThread: Equatable, Identifiable, Sendable {
    public typealias ID = Tagged<Self, UUID>

    public let id: ID
    public let title: String?
    public let participants: [User.ID]
    public let lastMessage: Message?
    public let lastActivityDate: Date
    public let unreadCount: Int
    public let isGroup: Bool

    public init(
        id: ID = .init(UUID()),
        title: String? = nil,
        participants: [User.ID],
        lastMessage: Message? = nil,
        lastActivityDate: Date = Date(),
        unreadCount: Int = 0,
        isGroup: Bool = false
    ) {
        self.id = id
        self.title = title
        self.participants = participants
        self.lastMessage = lastMessage
        self.lastActivityDate = lastActivityDate
        self.unreadCount = unreadCount
        self.isGroup = isGroup
    }

    /// Computed property to get a display title.
    /// For DMs, this would typically show the other person's name.
    /// For groups, shows the custom title or participant count.
    public var displayTitle: String {
        if let title = title {
            return title
        } else if isGroup {
            return "Group (\(participants.count))"
        } else {
            return "Chat"
        }
    }
}

// MARK: - Mock Data
//
// Mocks are exposed as named fixtures (dm, group, charlieDM, all) under a `mocks` namespace,
// matching the `User.mocks` and `Message.mocks` pattern.
//
public extension ChatThread {
    enum mocks {
        public static let dm = ChatThread(
            id: .init(UUID()),
            participants: [User.mocks.alice.id, User.mocks.bob.id],
            lastMessage: Message(
                text: "Hey, did you finish the TCA migration?",
                authorId: User.mocks.alice.id
            ),
            lastActivityDate: Date().addingTimeInterval(-300), // 5 minutes ago
            unreadCount: 2,
            isGroup: false
        )

        public static let group = ChatThread(
            id: .init(UUID()),
            title: "iOS Team",
            participants: User.mocks.all.map(\.id),
            lastMessage: Message(
                text: "Standup in 10 minutes!",
                authorId: User.mocks.bob.id
            ),
            lastActivityDate: Date().addingTimeInterval(-600), // 10 minutes ago
            unreadCount: 0,
            isGroup: true
        )

        public static let charlieDM = ChatThread(
            id: .init(UUID()),
            participants: [User.mocks.alice.id, User.mocks.charlie.id],
            lastMessage: Message(
                text: "Thanks for the code review!",
                authorId: User.mocks.charlie.id
            ),
            lastActivityDate: Date().addingTimeInterval(-3600), // 1 hour ago
            unreadCount: 0,
            isGroup: false
        )

        /// All seeded chat threads shown in the chat list.
        public static let all: [ChatThread] = [dm, group, charlieDM]
    }

    /// Canonical singular alias.
    static let mock = mocks.dm
}
