//
//  ContentView.swift
//  digi-ios
//
//  Created by Tazu Luisi on 10/3/25.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var sessionManager = SessionManager.shared

    var body: some View {
        Group {
            if sessionManager.isAuthenticated {
                CirclesView()
            } else {
                EmailAuthView {
                    // SessionManager updates inside the auth flow; the closure prevents auto-reset.
                }
            }
        }
        .animation(.easeInOut, value: sessionManager.isAuthenticated)
    }
}

#Preview {
    ContentView()
}
