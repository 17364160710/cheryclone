//
//  CheryCloneApp.swift
//  CheryClone
//
//  UI 结构与 cherycar 的 CheryCarApp / MainShellView / LoginView / UnauthorizedGateView 对应。
//  部署目标 16.3。不使用 onChange(of:initial:)、@Observable、SwiftData、
//  ContentUnavailableView、symbolEffect、scrollTargetBehavior 等 iOS 17+ API。
//

import SwiftUI

@main
struct CheryCloneApp: App {

    @StateObject private var store = AppStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(store.settings)
                .preferredColorScheme(.light)
                .task {
                    await store.bootstrap()
                }
                .onChange(of: scenePhase) { phase in
                    // iOS 16 可用的旧重载
                    if phase == .active, store.isLoggedIn {
                        Task { await store.refresh() }
                    }
                }
        }
    }
}

// MARK: - 根路由

struct RootView: View {
    @EnvironmentObject var store: AppStore

    var body: some View {
        Group {
            if store.isLoggedIn {
                MainShellView()
                    .transition(.opacity)
            } else if let reason = store.unauthorizedMessage, !reason.isEmpty {
                UnauthorizedGateView(message: reason)
                    .transition(.opacity)
            } else {
                LoginView()
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.28), value: store.isLoggedIn)
    }
}
