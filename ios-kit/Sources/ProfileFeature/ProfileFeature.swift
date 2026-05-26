//
//  ProfileFeature.swift
//  ios-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import ComposableArchitecture
import SwiftUI
import iOSModelsKit
import UserClient

@Reducer
public struct ProfileFeature: Sendable {
    public init() {}

    @ObservableState
    public struct State: Equatable {
        public var savedProfile: User?
        public var draftProfile: User?
        public var isLoading: Bool = false
        public var isSaving: Bool = false
        public var isEditing: Bool = false
        public var errorMessage: String?

        public init() {}

        /// True when the editable draft has diverged from the persisted profile.
        public var isDirty: Bool {
            guard let saved = savedProfile, let draft = draftProfile else { return false }
            return draft != saved
        }

        // Validation lives in state as a computed property so the Save button can read
        // `.disabled(!store.canSave)` with no separate validate() step or per-field error state
        // to keep in sync. The trade-off is a binary "Save dimmed" signal rather than pointed
        // field-level errors.
        /// Save is enabled when there are unsaved changes and the required name fields aren't blank.
        public var canSave: Bool {
            guard let draft = draftProfile, isDirty else { return false }
            let trimmedFirst = draft.firstName.trimmingCharacters(in: .whitespaces)
            let trimmedLast = draft.lastName.trimmingCharacters(in: .whitespaces)
            return !trimmedFirst.isEmpty && !trimmedLast.isEmpty
        }
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case onAppear
        case profileResponse(Result<User, Error>)
        case editTapped
        case cancelTapped
        case saveTapped
        case saveResponse(Result<User, Error>)
        case athleteTypeSelected(AthleteType)
        case avatarSelected(Data?)
        case bannerSelected(Data?)
    }

    @Dependency(\.userClient) var userClient

    public var body: some ReducerOf<Self> {
        BindingReducer()

        Reduce { state, action in
            switch action {
            case .binding:
                return .none

            case .onAppear:
                guard state.savedProfile == nil, !state.isLoading else { return .none }
                state.isLoading = true
                state.errorMessage = nil
                return .run { send in
                    await send(.profileResponse(
                        Result { try await userClient.currentUser() }
                    ))
                }

            case let .profileResponse(.success(user)):
                state.isLoading = false
                state.savedProfile = user
                state.draftProfile = user
                return .none

            case .profileResponse(.failure):
                state.isLoading = false
                state.errorMessage = "Couldn't load your profile. Please try again."
                return .none

            case .editTapped:
                guard state.savedProfile != nil else { return .none }
                state.errorMessage = nil
                state.isEditing = true
                return .none

            case .cancelTapped:
                state.draftProfile = state.savedProfile
                state.errorMessage = nil
                state.isEditing = false
                return .none

            case .saveTapped:
                guard state.canSave, let draft = state.draftProfile else { return .none }
                state.isSaving = true
                state.errorMessage = nil
                return .run { send in
                    await send(.saveResponse(Result {
                        try await userClient.updateProfile(draft)
                        return draft
                    }))
                }

            case let .saveResponse(.success(user)):
                state.isSaving = false
                state.isEditing = false
                state.savedProfile = user
                state.draftProfile = user
                return .none

            // Save-failure preserves the draft: only isSaving and errorMessage change, so the
            // user's typing survives a network blip and they can retry. Cancel is the deliberate
            // "give up" path that resets the draft.
            case .saveResponse(.failure):
                state.isSaving = false
                state.errorMessage = "Couldn't save your profile. Please try again."
                return .none

            case let .athleteTypeSelected(type):
                state.draftProfile?.athleteType = type
                return .none

            case let .avatarSelected(data):
                state.draftProfile?.avatarImageData = data
                return .none

            case let .bannerSelected(data):
                state.draftProfile?.bannerImageData = data
                return .none
            }
        }
    }
}

public struct ProfileView: View {
    @Bindable var store: StoreOf<ProfileFeature>

    public init(store: StoreOf<ProfileFeature>) {
        self.store = store
    }

    public var body: some View {
        NavigationStack {
            Group {
                if let saved = store.savedProfile,
                   let draftBinding = Binding($store.draftProfile) {
                    ProfileLoadedView(
                        saved: saved,
                        draft: draftBinding,
                        isEditing: store.isEditing,
                        onAvatarPick: { store.send(.avatarSelected($0)) },
                        onBannerPick: { store.send(.bannerSelected($0)) },
                        onAthleteTypeSelected: { store.send(.athleteTypeSelected($0)) }
                    )
                } else if store.isLoading {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ContentUnavailableView(
                        "Couldn't load profile",
                        systemImage: "person.crop.circle.badge.exclamationmark",
                        description: Text(store.errorMessage ?? "Try again later.")
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if store.savedProfile != nil {
                    if store.isEditing {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Cancel") { store.send(.cancelTapped) }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Save") { store.send(.saveTapped) }
                                .bold()
                                .disabled(!store.canSave || store.isSaving)
                        }
                    } else {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Edit") { store.send(.editTapped) }
                        }
                    }
                }
            }
            .onAppear { store.send(.onAppear) }
        }
    }
}

// MARK: - Previews

#Preview("View Mode — Loaded") {
    ProfileView(
        store: Store(
            initialState: ProfileFeature.State()
        ) {
            ProfileFeature()
                .dependency(\.userClient, .previewValue)
        }
    )
}

#Preview("Loading") {
    ProfileView(
        store: Store(
            initialState: ProfileFeature.State()
        ) {
            ProfileFeature()
                .dependency(\.userClient, ProfileFeaturePreviewClient.slow)
        }
    )
}

#Preview("Fetch failure") {
    ProfileView(
        store: Store(
            initialState: ProfileFeature.State()
        ) {
            ProfileFeature()
                .dependency(\.userClient, ProfileFeaturePreviewClient.failingFetch)
        }
    )
}

#Preview("Long bio + long names") {
    ProfileView(
        store: Store(
            initialState: {
                var state = ProfileFeature.State()
                state.savedProfile = .mocks.longNamed
                state.draftProfile = .mocks.longNamed
                return state
            }()
        ) {
            ProfileFeature()
                .dependency(\.userClient, .previewValue)
        }
    )
}

#Preview("Empty bio") {
    ProfileView(
        store: Store(
            initialState: {
                var state = ProfileFeature.State()
                state.savedProfile = .mocks.charlie
                state.draftProfile = .mocks.charlie
                return state
            }()
        ) {
            ProfileFeature()
                .dependency(\.userClient, .previewValue)
        }
    )
}

#Preview("Dark Mode — Loaded") {
    ProfileView(
        store: Store(
            initialState: ProfileFeature.State()
        ) {
            ProfileFeature()
                .dependency(\.userClient, .previewValue)
        }
    )
    .preferredColorScheme(.dark)
}

#Preview("Edit Mode — Runner") {
    ProfileView(
        store: Store(
            initialState: {
                var state = ProfileFeature.State()
                state.savedProfile = .mock
                state.draftProfile = .mock
                state.isEditing = true
                return state
            }()
        ) {
            ProfileFeature()
                .dependency(\.userClient, .previewValue)
        }
    )
}

#Preview("Edit Mode — Empty bio") {
    ProfileView(
        store: Store(
            initialState: {
                var state = ProfileFeature.State()
                state.savedProfile = .mocks.charlie
                state.draftProfile = .mocks.charlie
                state.isEditing = true
                return state
            }()
        ) {
            ProfileFeature()
                .dependency(\.userClient, .previewValue)
        }
    )
}

#Preview("Edit Mode — Save disabled (clean)") {
    ProfileView(
        store: Store(
            initialState: {
                var state = ProfileFeature.State()
                state.savedProfile = .mock
                state.draftProfile = .mock
                state.isEditing = true
                return state
            }()
        ) {
            ProfileFeature()
                .dependency(\.userClient, .previewValue)
        }
    )
}

#Preview("Edit Mode — Dark Mode") {
    ProfileView(
        store: Store(
            initialState: {
                var state = ProfileFeature.State()
                state.savedProfile = .mock
                state.draftProfile = .mock
                state.isEditing = true
                return state
            }()
        ) {
            ProfileFeature()
                .dependency(\.userClient, .previewValue)
        }
    )
    .preferredColorScheme(.dark)
}

// Preview helpers. Keep edge-case `UserClient` overrides out of the inline preview bodies.
private enum ProfileFeaturePreviewClient {
    static let slow = UserClient(
        currentUserId: { User.mocks.alice.id },
        currentUser: {
            try await Task.sleep(for: .seconds(60))
            return .mock
        },
        fetchUser: { _ in .mock },
        fetchUsers: { _ in [] },
        updateProfile: { _ in },
        cachedUsers: { [:] }
    )

    static let failingFetch = UserClient(
        currentUserId: { User.mocks.alice.id },
        currentUser: {
            struct FetchFailure: Error {}
            throw FetchFailure()
        },
        fetchUser: { _ in .mock },
        fetchUsers: { _ in [] },
        updateProfile: { _ in },
        cachedUsers: { [:] }
    )
}
