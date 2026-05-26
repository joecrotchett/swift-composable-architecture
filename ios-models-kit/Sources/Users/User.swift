//
//  User.swift
//  ios-models-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import Foundation
import Tagged

public struct User: Equatable, Identifiable, Sendable {
    public typealias ID = Tagged<Self, String>

    public let id: ID
    public let username: String
    public let avatarURL: URL?
    public let joinedDate: Date
    public let isOnline: Bool

    // Name is split into first/last for form-friendly editing; `displayName` recombines them.
    // `bio` is a mutable empty-defaulting string so the profile editor can mutate it in place.
    public var firstName: String
    public var lastName: String
    public var dob: Date
    public var athleteType: AthleteType
    public var location: String
    public var bio: String
    public var avatarImageData: Data?
    public var bannerImageData: Data?

    public init(
        id: ID,
        username: String,
        firstName: String,
        lastName: String,
        dob: Date,
        athleteType: AthleteType,
        location: String = "",
        bio: String = "",
        avatarImageData: Data? = nil,
        bannerImageData: Data? = nil,
        avatarURL: URL? = nil,
        joinedDate: Date = Date(),
        isOnline: Bool = false
    ) {
        self.id = id
        self.username = username
        self.firstName = firstName
        self.lastName = lastName
        self.dob = dob
        self.athleteType = athleteType
        self.location = location
        self.bio = bio
        self.avatarImageData = avatarImageData
        self.bannerImageData = bannerImageData
        self.avatarURL = avatarURL
        self.joinedDate = joinedDate
        self.isOnline = isOnline
    }

    /// First + last, falling back to `username` so chat headers never go blank.
    public var displayName: String {
        let trimmed = "\(firstName) \(lastName)".trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? username : trimmed
    }

    /// Avatar fallback when there's no image.
    public var initials: String {
        let first = firstName.first.map(String.init) ?? ""
        let last = lastName.first.map(String.init) ?? ""
        return (first + last).uppercased()
    }

    public var age: Int {
        Calendar.current.dateComponents([.year], from: dob, to: .now).year ?? 0
    }
}

// MARK: - Mock Data
//
// Mocks are exposed as named individuals (alice, bob, charlie) under a `mocks` namespace rather
// than a positional array, plus an edge-case fixture (longNamed) for long-content rendering, a
// deterministic `dob()` helper for stable age fixtures, and an `all` aggregate. Naming each
// fixture keeps call sites readable and prevents reordering from silently breaking a test.
//
public extension User {
    enum mocks {
        public static let alice = User(
            id: .init("user-1"),
            username: "alice_doe",
            firstName: "Alice",
            lastName: "Doe",
            // Pinned to June 13, 1992 so the age-boundary test fixtures stay stable.
            dob: dob(year: 1992, month: 6, day: 13),
            athleteType: .runner,
            location: "Denver, Colorado",
            bio: "Marathoner & weekend trail runner. Chasing PRs and good coffee. Always up for a long run on the foothills.",
            avatarImageData: nil,
            bannerImageData: nil,
            avatarURL: nil, // empty-state by default; chat shows her initials until she picks a photo
            joinedDate: Date().addingTimeInterval(-365 * 24 * 60 * 60),
            isOnline: true
        )

        public static let bob = User(
            id: .init("user-2"),
            username: "bob_smith",
            firstName: "Bob",
            lastName: "Smith",
            dob: dob(year: 1990, month: 4, day: 22),
            athleteType: .cyclist,
            location: "San Francisco, CA",
            bio: "Building cool stuff with SwiftUI",
            avatarURL: URL(string: "https://i.pravatar.cc/150?u=bob"),
            joinedDate: Date().addingTimeInterval(-180 * 24 * 60 * 60),
            isOnline: false
        )

        public static let charlie = User(
            id: .init("user-3"),
            username: "charlie_brown",
            firstName: "Charlie",
            lastName: "Brown",
            dob: dob(year: 1995, month: 11, day: 3),
            athleteType: .climber,
            location: "Boulder, CO",
            bio: "",
            avatarURL: URL(string: "https://i.pravatar.cc/150?u=charlie"),
            joinedDate: Date().addingTimeInterval(-30 * 24 * 60 * 60),
            isOnline: true
        )

        /// Edge-case fixture for long-content rendering across features: long display
        /// name (chat headers, quoted snippets, reply pill), long bio (profile About card),
        /// long location (profile hero subtitle).
        public static let longNamed = User(
            id: .init("user-long"),
            username: "max_fw3",
            firstName: "Maximillian",
            lastName: "Featherstonehaugh-Whitley III",
            dob: dob(year: 1985, month: 1, day: 1),
            athleteType: .climber,
            location: "Salt Lake City, Utah, United States of America",
            bio: "Trad climber and weekend boulderer chasing first ascents in the Wasatch. Spent the last decade splitting time between Indian Creek and the Cottonwoods. Coffee snob, gear nerd, and reluctant rope-gun for friends with bigger objectives than mine.",
            avatarURL: nil,
            isOnline: false
        )

        /// The regular cast of users (excludes edge-case fixtures like `longNamed`).
        public static let all: [User] = [alice, bob, charlie]

        /// Build a deterministic date for mock DOBs.
        private static func dob(year: Int, month: Int, day: Int) -> Date {
            var components = DateComponents()
            components.year = year
            components.month = month
            components.day = day
            return Calendar(identifier: .gregorian).date(from: components) ?? Date()
        }
    }

    /// Canonical singular alias, used where any User will do.
    static let mock = mocks.alice
}
