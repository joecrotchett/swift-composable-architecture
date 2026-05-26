//
//  Tapback.swift
//  ios-models-kit
//
//  Created by Joe Crotchett on 2026-05-08.
//

import Foundation
import Tagged

public struct Tapback: Equatable, Identifiable, Sendable {
    public typealias ID = Tagged<Self, UUID>
    
    public let id: ID
    public let emoji: String
    public let userId: User.ID
    
    public init(
        id: ID = .init(UUID()),
        emoji: String,
        userId: User.ID
    ) {
        self.id = id
        self.emoji = emoji
        self.userId = userId
    }
}
