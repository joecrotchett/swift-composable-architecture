//
//  AthleteType.swift
//  ios-models-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

// Athlete sport enum used by the Profile feature (runner, cyclist, climber, MTB), with a
// display name and emoji per case. Lives alongside `User` since it's a field on `User`.

import Foundation

public enum AthleteType: String, CaseIterable, Codable, Sendable {
    case runner
    case cyclist
    case climber
    case mtb

    public var displayName: String {
        switch self {
        case .runner: "Runner"
        case .cyclist: "Cyclist"
        case .climber: "Climber"
        case .mtb: "MTB"
        }
    }

    public var emoji: String {
        switch self {
        case .runner: "🏃"
        case .cyclist: "🚴"
        case .climber: "🧗"
        case .mtb: "🚵"
        }
    }
}
