//
//  ChatClient.swift
//  ios-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import ComposableArchitecture
import Foundation
import iOSModelsKit

@DependencyClient
public struct ChatClient: Sendable {
    public var fetchChatThreads: @Sendable () async throws -> [ChatThread]
    public var fetchMessages: @Sendable (ChatThread.ID) async throws -> [Message]
    public var sendMessage: @Sendable (Message, ChatThread.ID) async throws -> Void
    public var markAsRead: @Sendable (ChatThread.ID) async throws -> Void
}

extension DependencyValues {
    public var chatClient: ChatClient {
        get { self[ChatClient.self] }
        set { self[ChatClient.self] = newValue }
    }
}

extension ChatClient: DependencyKey {
    public static let liveValue = Self(
        fetchChatThreads: {
            try await Task.sleep(for: .seconds(1))
            return ChatThread.mocks.all
        },
        fetchMessages: { threadId in
            try await Task.sleep(for: .seconds(0.5))
            
            // Return mock messages based on thread
            if threadId == ChatThread.mocks.dm.id {
                return Message.mocks.thread
            } else {
                return [
                    Message(
                        text: "Welcome to the iOS Team chat!",
                        authorId: User.mocks.bob.id,
                        timestamp: Date().addingTimeInterval(-3600)
                    ),
                    Message(
                        text: "Don't forget about our standup at 10am",
                        authorId: User.mocks.alice.id,
                        timestamp: Date().addingTimeInterval(-1800)
                    ),
                    Message(
                        text: "I'll be there! Working on the TCA migration",
                        authorId: User.mocks.charlie.id,
                        timestamp: Date().addingTimeInterval(-900)
                    )
                ]
            }
        },
        sendMessage: { message, threadId in
            try await Task.sleep(for: .seconds(0.3))
            print("Sending message to thread \(threadId): \(message.text)")
        },
        markAsRead: { threadId in
            try await Task.sleep(for: .seconds(0.1))
            print("Marking thread \(threadId) as read")
        }
    )
    
    public static let testValue = Self()
    
    public static let previewValue = Self(
        fetchChatThreads: {
            return ChatThread.mocks.all
        },
        fetchMessages: { _ in
            return Message.mocks.thread
        },
        sendMessage: { _, _ in },
        markAsRead: { _ in }
    )
    
    public static let empty = Self(
        fetchChatThreads: { [] },
        fetchMessages: { _ in [] },
        sendMessage: { _, _ in },
        markAsRead: { _ in }
    )
}
