//
//  AppFeature.swift
//  ios-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import ComposableArchitecture
import SwiftUI
import ChatListFeature
import ProfileFeature
import iOSModelsKit
import UserClient

@Reducer
public struct AppFeature: Sendable {
    public init() {}

    @ObservableState
    public struct State: Equatable {
        var chatList = ChatListFeature.State()
        var profile = ProfileFeature.State()
        var selectedTab: Tab = .chats
        /// The canonical record of the signed-in user. Loaded on appear and refreshed when
        /// Profile saves, then mirrored into any open chat detail so the chat avatar tracks
        /// profile edits.
        var currentUser: User?

        public init() {}
    }

    public enum Tab: String, CaseIterable {
        case chats
        case profile

        var title: String {
            switch self {
            case .chats: return "Chats"
            case .profile: return "Profile"
            }
        }

        var systemImage: String {
            switch self {
            case .chats: return "message.fill"
            case .profile: return "person.fill"
            }
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case chatList(ChatListFeature.Action)
        case profile(ProfileFeature.Action)
        case onAppear
        case currentUserResponse(Result<User, Error>)
    }

    @Dependency(\.userClient) var userClient

    public var body: some ReducerOf<Self> {
        BindingReducer()

        Scope(state: \.chatList, action: \.chatList) {
            ChatListFeature()
        }

        Scope(state: \.profile, action: \.profile) {
            ProfileFeature()
        }

        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            // The guard makes onAppear idempotent across re-appearances (foreground returns, etc.).
            case .onAppear:
                guard state.currentUser == nil else { return .none }
                return .run { send in
                    await send(.currentUserResponse(
                        Result { try await userClient.currentUser() }
                    ))
                }

            // Write to the top-level field and mirror into any open chat detail.
            case let .currentUserResponse(.success(user)):
                state.currentUser = user
                state.chatList.chatDetail?.currentUser = user
                return .none

            case .currentUserResponse(.failure):
                // Non-fatal: chat falls back to initials until the next load or save lands.
                return .none

            // Profile's load returned a user; mirror it up.
            case let .profile(.profileResponse(.success(user))):
                state.currentUser = user
                state.chatList.chatDetail?.currentUser = user
                return .none

            // Profile saved a user; mirror it up and into any open chat. This is what makes a
            // picked profile photo show up in the chat row immediately.
            case let .profile(.saveResponse(.success(user))):
                state.currentUser = user
                state.chatList.chatDetail?.currentUser = user
                return .none

            // Inject the latest currentUser into the freshly-built chatDetail when a thread opens.
            case .chatList(.chatThreadTapped):
                let me = state.currentUser
                state.chatList.chatDetail?.currentUser = me
                return .none

            case .chatList:
                return .none

            case .profile:
                return .none
            }
        }
    }
}

public struct AppView: View {
    @Bindable var store: StoreOf<AppFeature>

    public init(store: StoreOf<AppFeature>) {
        self.store = store
    }

    public var body: some View {
        TabView(selection: $store.selectedTab) {
            ChatListView(
                store: store.scope(state: \.chatList, action: \.chatList)
            )
            .tabItem {
                Label(AppFeature.Tab.chats.title, systemImage: AppFeature.Tab.chats.systemImage)
            }
            .tag(AppFeature.Tab.chats)

            ProfileView(
                store: store.scope(state: \.profile, action: \.profile)
            )
            .tabItem {
                Label(AppFeature.Tab.profile.title, systemImage: AppFeature.Tab.profile.systemImage)
            }
            .tag(AppFeature.Tab.profile)
        }
        // Kick off the current-user load when the tab bar appears.
        .onAppear { store.send(.onAppear) }
    }
}

#Preview {
    AppView(
        store: Store(
            initialState: AppFeature.State()
        ) {
            AppFeature()
                .dependency(\.userClient, .previewValue)
        }
    )
}
