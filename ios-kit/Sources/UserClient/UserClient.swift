//
//  UserClient.swift
//  ios-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import ComposableArchitecture
import Foundation
import iOSModelsKit
import Tagged

@DependencyClient
public struct UserClient: Sendable {
    public var currentUserId: @Sendable () -> User.ID = { User.mocks.alice.id }
    public var currentUser: @Sendable () async throws -> User
    public var fetchUser: @Sendable (User.ID) async throws -> User
    public var fetchUsers: @Sendable ([User.ID]) async throws -> [User]
    public var updateProfile: @Sendable (User) async throws -> Void
    public var cachedUsers: @Sendable () -> [User.ID: User] = { [:] }
}

extension DependencyValues {
    public var userClient: UserClient {
        get { self[UserClient.self] }
        set { self[UserClient.self] = newValue }
    }
}

extension UserClient: DependencyKey {
    public static let liveValue = Self(
        currentUserId: { User.mocks.alice.id },
        currentUser: {
            try await Task.sleep(for: .seconds(0.5))
            return User.mocks.alice
        },
        fetchUser: { userId in
            try await Task.sleep(for: .seconds(0.3))
            return User.mocks.all.first { $0.id == userId } ?? User.mock
        },
        fetchUsers: { userIds in
            try await Task.sleep(for: .seconds(0.5))
            return User.mocks.all.filter { userIds.contains($0.id) }
        },
        updateProfile: { user in
            try await Task.sleep(for: .seconds(0.5))
            print("Updating profile for user: \(user.displayName)")
        },
        cachedUsers: {
            // In a real app, this would return cached user data.
            Dictionary(uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) })
        }
    )

    public static let testValue = Self()

    public static let previewValue = Self(
        currentUserId: { User.mocks.alice.id },
        currentUser: { User.mocks.alice },
        fetchUser: { userId in
            User.mocks.all.first { $0.id == userId } ?? User.mock
        },
        fetchUsers: { userIds in
            User.mocks.all.filter { userIds.contains($0.id) }
        },
        updateProfile: { _ in },
        cachedUsers: {
            Dictionary(uniqueKeysWithValues: User.mocks.all.map { ($0.id, $0) })
        }
    )
}
