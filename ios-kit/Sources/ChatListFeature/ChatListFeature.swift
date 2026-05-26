//
//  ChatListFeature.swift
//  ios-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import ComposableArchitecture
import SwiftUI
import iOSModelsKit
import ChatDetailFeature

@Reducer
public struct ChatListFeature : Sendable{
    public init() {}
    
    @ObservableState
    public struct State: Equatable {
        var chatThreads: IdentifiedArrayOf<ChatThread> = []
        var isLoading = false
        /// Public so AppFeature can write the latest user into the detail state from outside
        /// this module when Profile saves or a new chat opens.
        @Presents public var chatDetail: ChatDetailFeature.State?

        public init() {}
    }
    
    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case onAppear
        case chatThreadsResponse(Result<[ChatThread], Error>)
        case chatThreadTapped(ChatThread.ID)
        case chatDetail(PresentationAction<ChatDetailFeature.Action>)
    }
    
    @Dependency(\.chatClient) var chatClient
    
    public var body: some ReducerOf<Self> {
        BindingReducer()
        
        Reduce { state, action in
            switch action {
            case .binding:
                return .none
                
            case .onAppear:
                state.isLoading = true
                return .run { send in
                    await send(.chatThreadsResponse(
                        Result { try await chatClient.fetchChatThreads() }
                    ))
                }
                
            case let .chatThreadsResponse(.success(threads)):
                state.isLoading = false
                state.chatThreads = IdentifiedArray(uniqueElements: threads)
                return .none
                
            case let .chatThreadsResponse(.failure(error)):
                state.isLoading = false
                // TODO: Handle error
                print("Error loading chat threads: \(error)")
                return .none
                                
            case let .chatThreadTapped(threadId):
                guard let thread = state.chatThreads[id: threadId] else { return .none }
                state.chatDetail = ChatDetailFeature.State(chatThread: thread)
                return .none
                
            case .chatDetail:
                return .none
            }
        }
        .ifLet(\.$chatDetail, action: \.chatDetail) {
            ChatDetailFeature()
        }
    }
}

public struct ChatListView: View {
    @Bindable var store: StoreOf<ChatListFeature>
    
    public init(store: StoreOf<ChatListFeature>) {
        self.store = store
    }
    
    public var body: some View {
        NavigationStack {
            Group {
                if store.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if store.chatThreads.isEmpty {
                    ContentUnavailableView(
                        "No Chats",
                        systemImage: "message",
                        description: Text("Start a conversation to see it here")
                    )
                } else {
                    List(store.chatThreads) { thread in
                        Button {
                            store.send(.chatThreadTapped(thread.id))
                        } label: {
                            ChatThreadRowView(thread: thread)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("Chats")
            .onAppear {
                store.send(.onAppear)
            }
        }
        .sheet(
            item: $store.scope(state: \.chatDetail, action: \.chatDetail)
        ) { chatDetailStore in
            NavigationStack {
                ChatDetailView(store: chatDetailStore)
            }
        }
    }
}

struct ChatThreadRowView: View {
    let thread: ChatThread
    
    var body: some View {
        HStack(spacing: 12) {
            // Avatar placeholder
            Circle()
                .fill(Color.gray.opacity(0.3))
                .frame(width: 50, height: 50)
                .overlay(
                    Text(thread.displayTitle.prefix(1).uppercased())
                        .font(.headline)
                        .foregroundColor(.primary)
                )
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(thread.displayTitle)
                        .font(.headline)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    if let lastMessage = thread.lastMessage {
                        Text(lastMessage.timestamp, style: .time)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                if let lastMessage = thread.lastMessage {
                    Text(lastMessage.text)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }
            
            if thread.unreadCount > 0 {
                Text("\(thread.unreadCount)")
                    .font(.caption)
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.blue)
                    .clipShape(Capsule())
            }
        }
        .padding(.vertical, 4)
    }
}

#Preview("Chat List") {
    ChatListView(
        store: Store(
            initialState: ChatListFeature.State()
        ) {
            ChatListFeature()
                .dependency(\.chatClient, .previewValue)
        }
    )
}

#Preview("Chat List - Empty") {
    ChatListView(
        store: Store(
            initialState: ChatListFeature.State()
        ) {
            ChatListFeature()
                .dependency(\.chatClient, .empty)
        }
    )
}
