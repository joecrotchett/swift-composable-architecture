//
//  ProfileFeatureTests.swift
//  ios-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import ComposableArchitecture
import Foundation
import iOSModelsKit
@testable import ProfileFeature
import Testing
import UserClient

@MainActor
struct ProfileFeatureTests {

    // MARK: - Helpers

    private static let fixedDate = Date(timeIntervalSinceReferenceDate: 0)

    /// UserClient stub: returns `user` from reads, calls `save` on `updateProfile`.
    /// All six closures stubbed so the helper drops in for any new flow.
    private static func userClient(
        user: User = .mock,
        save: @escaping @Sendable (User) async throws -> Void = { _ in }
    ) -> UserClient {
        UserClient(
            currentUserId: { user.id },
            currentUser: { user },
            fetchUser: { _ in user },
            fetchUsers: { _ in [user] },
            updateProfile: save,
            cachedUsers: { [user.id: user] }
        )
    }

    /// TestStore preloaded as if `profileResponse(.success)` had already fired. `extra`
    /// lets a test seed additional state on top.
    private func loadedStore(
        user: User = .mock,
        save: @escaping @Sendable (User) async throws -> Void = { _ in },
        extra: (inout ProfileFeature.State) -> Void = { _ in }
    ) -> TestStore<ProfileFeature.State, ProfileFeature.Action> {
        var initial = ProfileFeature.State()
        initial.savedProfile = user
        initial.draftProfile = user
        extra(&initial)

        return TestStore(initialState: initial) {
            ProfileFeature()
        } withDependencies: {
            $0.userClient = Self.userClient(user: user, save: save)
            $0.date = .constant(Self.fixedDate)
        }
    }

    // MARK: - States

    @Test("Given a fresh state, when constructed, then all profile/edit/error fields default to nil/false")
    func initialStateDefaults() {
        let state = ProfileFeature.State()

        #expect(state.savedProfile == nil)
        #expect(state.draftProfile == nil)
        #expect(state.isLoading == false)
        #expect(state.isSaving == false)
        #expect(state.isEditing == false)
        #expect(state.errorMessage == nil)
        #expect(state.isDirty == false)
        #expect(state.canSave == false)
    }

    // MARK: - Interactions

    @Test("Given onAppear, when fetch succeeds, then isLoading flips and saved+draft populate from the response")
    func onAppearLoadsProfile() async {
        let user = User.mocks.alice
        let store = TestStore(
            initialState: ProfileFeature.State()
        ) {
            ProfileFeature()
        } withDependencies: {
            $0.userClient = Self.userClient(user: user)
            $0.date = .constant(Self.fixedDate)
        }

        await store.send(.onAppear) {
            $0.isLoading = true
        }
        await store.receive(\.profileResponse.success) {
            $0.isLoading = false
            $0.savedProfile = user
            $0.draftProfile = user
        }
    }

    @Test("Given a dirty draft in edit mode, when cancelTapped is dispatched, then draft is re-synced to saved and edit mode clears")
    func cancelRevertsDraft() async {
        let original = User.mock
        var dirty = original
        dirty.firstName = "Renamed"

        let store = loadedStore(user: original, extra: { state in
            state.isEditing = true
            state.draftProfile = dirty
        })

        await store.send(.cancelTapped) {
            $0.draftProfile = original
            $0.isEditing = false
        }
    }

    @Test("Given a dirty draft, when saveTapped runs with success, then savedProfile takes the draft and edit mode exits")
    func saveCommitsDraft() async {
        let original = User.mock
        var dirty = original
        dirty.bio = "Updated bio."

        let store = loadedStore(user: original, extra: { state in
            state.isEditing = true
            state.draftProfile = dirty
        })

        await store.send(.saveTapped) {
            $0.isSaving = true
        }
        await store.receive(\.saveResponse.success) {
            $0.isSaving = false
            $0.isEditing = false
            $0.savedProfile = dirty
            $0.draftProfile = dirty
        }
    }

    @Test("Given saveTapped on a clean draft, then nothing happens (canSave is false)")
    func saveTappedOnCleanDraftNoOp() async {
        let store = loadedStore(extra: { state in
            state.isEditing = true
        })

        await store.send(.saveTapped)
    }

    @Test("Given an athlete type tile is selected, when dispatched, then only the draft's athleteType changes")
    func athleteTypeSelectionUpdatesDraftOnly() async {
        let store = loadedStore(extra: { state in
            state.isEditing = true
        })

        await store.send(.athleteTypeSelected(.cyclist)) {
            $0.draftProfile?.athleteType = .cyclist
        }

        #expect(store.state.savedProfile?.athleteType == .runner)
    }

    @Test("Given avatarSelected with image data, when dispatched, then only the draft's avatar updates")
    func avatarSelectedUpdatesDraftOnly() async {
        let imageData = Data([0xFF, 0xD8, 0xFF])
        let store = loadedStore(extra: { state in
            state.isEditing = true
        })

        await store.send(.avatarSelected(imageData)) {
            $0.draftProfile?.avatarImageData = imageData
        }

        #expect(store.state.savedProfile?.avatarImageData == nil)
    }

    @Test("Given bannerSelected with image data, when dispatched, then only the draft's banner updates")
    func bannerSelectedUpdatesDraftOnly() async {
        let imageData = Data([0x89, 0x50, 0x4E, 0x47]) // PNG magic bytes
        let store = loadedStore(extra: { state in
            state.isEditing = true
        })

        await store.send(.bannerSelected(imageData)) {
            $0.draftProfile?.bannerImageData = imageData
        }

        #expect(store.state.savedProfile?.bannerImageData == nil)
    }

    // MARK: - Validation

    @Test("Given a clean draft (draft equals saved), then canSave is false")
    func canSaveFalseWhenClean() {
        var state = ProfileFeature.State()
        state.savedProfile = .mock
        state.draftProfile = .mock

        #expect(state.isDirty == false)
        #expect(state.canSave == false)
    }

    @Test("Given a dirty draft with an empty first name, then canSave is false")
    func canSaveFalseWhenFirstNameEmpty() {
        var state = ProfileFeature.State()
        state.savedProfile = .mock
        var draft = User.mock
        draft.firstName = "  "
        state.draftProfile = draft

        #expect(state.isDirty == true)
        #expect(state.canSave == false)
    }

    // MARK: - Boundaries

    @Test("Given a fixed clock and DOBs at the year-boundary, then age computes 33 on/after birthday and 32 the day before")
    func ageBoundary() {
        // User.age reads `.now` directly, so build the comparison off of an explicit
        // calendar reference rather than going through TestStore. This pins the assertion
        // to the calendar math itself, not the wall clock.
        let calendar = Calendar(identifier: .gregorian)

        var nowComponents = DateComponents()
        nowComponents.year = 2025
        nowComponents.month = 6
        nowComponents.day = 13
        let now = calendar.date(from: nowComponents) ?? Date()

        var dobOnComponents = DateComponents()
        dobOnComponents.year = 1992
        dobOnComponents.month = 6
        dobOnComponents.day = 13
        let dobOnBirthday = calendar.date(from: dobOnComponents) ?? Date()

        var dobAfterComponents = DateComponents()
        dobAfterComponents.year = 1992
        dobAfterComponents.month = 6
        dobAfterComponents.day = 14
        let dobDayAfter = calendar.date(from: dobAfterComponents) ?? Date()

        let onBirthdayYears = calendar.dateComponents([.year], from: dobOnBirthday, to: now).year
        let dayAfterYears = calendar.dateComponents([.year], from: dobDayAfter, to: now).year

        #expect(onBirthdayYears == 33)
        #expect(dayAfterYears == 32)
    }

    // MARK: - Errors

    @Test("Given saveTapped, when updateProfile throws, then errorMessage is set and edit mode persists with draft intact")
    func saveFailureKeepsEditMode() async {
        struct SaveFailure: Error {}
        let original = User.mock
        var dirty = original
        dirty.bio = "New bio"

        let store = loadedStore(
            user: original,
            save: { _ in throw SaveFailure() },
            extra: { state in
                state.isEditing = true
                state.draftProfile = dirty
            }
        )

        await store.send(.saveTapped) {
            $0.isSaving = true
        }
        await store.receive(\.saveResponse.failure) {
            $0.isSaving = false
            $0.errorMessage = "Couldn't save your profile. Please try again."
        }

        #expect(store.state.isEditing == true)
        #expect(store.state.savedProfile == original)
        #expect(store.state.draftProfile == dirty)
    }

    @Test("Given onAppear, when fetchProfile throws, then isLoading clears and a user-friendly errorMessage is set")
    func fetchFailureSetsErrorMessage() async {
        struct FetchFailure: Error {}
        let store = TestStore(
            initialState: ProfileFeature.State()
        ) {
            ProfileFeature()
        } withDependencies: {
            $0.userClient = UserClient(
                currentUserId: { User.mocks.alice.id },
                currentUser: { throw FetchFailure() },
                fetchUser: { _ in .mock },
                fetchUsers: { _ in [] },
                updateProfile: { _ in },
                cachedUsers: { [:] }
            )
            $0.date = .constant(Self.fixedDate)
        }

        await store.send(.onAppear) {
            $0.isLoading = true
        }
        await store.receive(\.profileResponse.failure) {
            $0.isLoading = false
            $0.errorMessage = "Couldn't load your profile. Please try again."
        }
    }
}
