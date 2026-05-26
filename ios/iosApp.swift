//
//  iosApp.swift
//  ios
//
//  Created by Joe Crotchett on 2026-05-08.
//

import AppFeature
import ComposableArchitecture
import SwiftUI

@main
struct iosApp: App {
    @MainActor
    static let store = Store(initialState: AppFeature.State()) {
        AppFeature()
    }
    
    var body: some Scene {
        WindowGroup {
            AppView(store: Self.store)
        }
    }
}
