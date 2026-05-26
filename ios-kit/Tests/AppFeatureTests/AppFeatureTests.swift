//
//  AppFeatureTests.swift
//  ios-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

@testable import AppFeature
import ChatClient
@testable import ChatDetailFeature
@testable import ChatListFeature
import ComposableArchitecture
import Foundation
import iOSModelsKit
import Testing
import UserClient

@MainActor
struct AppFeatureTests {

    // MARK: - Helpers

    private static func userClient(user: User = .mock) -> UserClient {
        UserClient(
            currentUserId: { user.id },
            currentUser: { user },
            fetchUser: { _ in user },
            fetchUsers: { _ in [user] },
            updateProfile: { _ in },
            cachedUsers: { [user.id: user] }
        )
    }

    private static func chatClient(threads: [ChatThread] = []) -> ChatClient {
        ChatClient(
            fetchChatThreads: { threads },
            fetchMessages: { _ in [] },
            sendMessage: { _, _ in },
            markAsRead: { _ in }
        )
    }

    // MARK: - Interactions

    @Test("Given onAppear, when currentUser fetch succeeds, then state.currentUser populates")
    func onAppearLoadsCurrentUser() async {
        let user = User.mocks.alice
        let store = TestStore(initialState: AppFeature.State()) {
            AppFeature()
        } withDependencies: {
            $0.userClient = Self.userClient(user: user)
        }

        await store.send(.onAppear)
        await store.receive(\.currentUserResponse.success) {
            $0.currentUser = user
        }
    }

    @Test("Given an open chat detail, when a profile save succeeds, then state.currentUser mirrors and the open chat detail receives the same user")
    func saveSuccessMirrorsToCurrentUserAndOpenChatDetail() async {
        let original = User.mock
        var updated = original
        updated.bio = "Updated marathoner bio."

        // Seed AppFeature with the original user already loaded and a chat detail open.
        var initial = AppFeature.State()
        initial.currentUser = original
        initial.chatList.chatDetail = ChatDetailFeature.State(
            chatThread: .mocks.dm,
            currentUser: original
        )

        let store = TestStore(initialState: initial) {
            AppFeature()
        } withDependencies: {
            $0.userClient = Self.userClient(user: updated)
            $0.chatClient = Self.chatClient()
            $0.uuid = .incrementing
            $0.date = .constant(Date(timeIntervalSinceReferenceDate: 0))
        }

        await store.send(.profile(.saveResponse(.success(updated)))) {
            // Profile reducer's own state delta:
            $0.profile.savedProfile = updated
            $0.profile.draftProfile = updated
            // AppFeature mirror to top-level + open chat detail:
            $0.currentUser = updated
            $0.chatList.chatDetail?.currentUser = updated
        }
    }

    @Test("Given currentUser is loaded, when a chat thread is tapped, then the new chat detail receives currentUser at construction")
    func chatThreadTappedInjectsCurrentUserIntoNewDetail() async {
        let user = User.mock
        let thread = ChatThread.mocks.dm

        var initial = AppFeature.State()
        initial.currentUser = user
        initial.chatList.chatThreads = IdentifiedArray(uniqueElements: [thread])

        let store = TestStore(initialState: initial) {
            AppFeature()
        } withDependencies: {
            $0.userClient = Self.userClient(user: user)
            $0.chatClient = Self.chatClient()
            $0.uuid = .incrementing
            $0.date = .constant(Date(timeIntervalSinceReferenceDate: 0))
        }

        await store.send(.chatList(.chatThreadTapped(thread.id))) {
            // ChatList's scope creates the chat detail (without currentUser),
            // then AppFeature's parent Reduce injects it.
            $0.chatList.chatDetail = ChatDetailFeature.State(
                chatThread: thread,
                currentUser: user
            )
        }
    }
}
