//
//  MindArenaApp.swift
//  MindArena
//
//  Created by BP-36-201-02 on 03/12/2026.
//

import SwiftUI
import FirebaseCore

class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions:
                     [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        FirebaseApp.configure()   // Connect the app to Firebase
        return true
    }
}

@main
struct MindArenaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate

    // One shared session for the whole app, passed down through the environment.
    @State private var session = SessionStore(auth: FirebaseAuthService())

    // Atlas lives as long as the app, so he only says hello once per launch.
    @State private var atlas = AtlasDirector(startsBehindSplash: true)

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(session)
                .environment(atlas)
                .modifier(AppPreferencesModifier(user: session.currentUser))
                // With an Arabic keyboard, empty text fields jumped to the right side.
                .multilineTextAlignment(strategy: .layoutBased)
        }
    }
}
