//
//  MainShellView.swift
//  CheryClone
//
//  主壳。Tab 结构对应 cherycar 的 ShellPage:
//  home / detail / location / trips / profile
//  （security、settings 从「我的」二级进入）
//

import SwiftUI

struct MainShellView: View {

    @EnvironmentObject var store: AppStore
    @EnvironmentObject var settings: AppSettings

    @State private var page: ShellPage = .home

    var body: some View {
        ZStack(alignment: .bottom) {
            Theme.pageBG.ignoresSafeArea()

            Group {
                switch page {
                case .home:     HomeView()
                case .detail:   DetailView()
                case .location: LocationView()
                case .trips:    TripsView()
                case .profile:
                    // 「我的」需要导航栈来 push 设置与车控面板
                    NavigationStack {
                        ProfileView()
                    }
                    .tint(Theme.accent)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            TabBar(selection: $page)
        }
        .sheet(isPresented: $store.pinSheetPresented) {
            PinSheet()
                .environmentObject(store)
                .presentationDetents([.height(390)])
                .presentationDragIndicator(.visible)
        }
    }
}

// MARK: - 页面枚举

enum ShellPage: String, CaseIterable, Identifiable {
    case home, detail, location, trips, profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home:     return "首页"
        case .detail:   return "车况"
        case .location: return "位置"
        case .trips:    return "行程"
        case .profile:  return "我的"
        }
    }

    var symbol: String {
        switch self {
        case .home:     return "house.fill"
        case .detail:   return "gauge"
        case .location: return "location.fill"
        case .trips:    return "clock.arrow.circlepath"
        case .profile:  return "person.crop.circle"
        }
    }
}

// MARK: - 自定义标签栏

struct TabBar: View {
    @Binding var selection: ShellPage

    var body: some View {
        HStack(spacing: 0) {
            ForEach(ShellPage.allCases) { item in
                Button {
                    guard selection != item else { return }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selection = item
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 19, weight: selection == item ? .semibold : .regular))
                        Text(item.title)
                            .font(.system(size: 10, weight: selection == item ? .semibold : .regular))
                    }
                    .foregroundStyle(selection == item ? Theme.accent : Theme.textTertiary)
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 10)
        .padding(.bottom, 6)
        .background(
            Theme.cardBG
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Theme.separator)
                        .frame(height: 0.5)
                }
                .ignoresSafeArea(edges: .bottom)
        )
    }
}

// MARK: - 通用卡片

struct PanelCard<Content: View>: View {
    var padding: CGFloat
    let content: Content

    /// 显式声明 @ViewBuilder init：memberwise initializer 不会带 ViewBuilder 标注，
    /// 那样 PanelCard { ... } 的尾随闭包无法匹配已构建好的 Content。
    init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(Theme.cardBG)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .stroke(Theme.separator, lineWidth: 0.5)
            )
    }
}

// MARK: - 分区标题

struct SectionHeader: View {
    let title: String
    var trailing: String?

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textSecondary)
            Spacer()
            if let t = trailing {
                Text(t)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
    }
}

// MARK: - 空态

struct EmptyHint: View {
    let symbol: String
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 34, weight: .light))
                .foregroundStyle(Theme.textTertiary)
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
            if let s = subtitle {
                Text(s)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textTertiary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}

// MARK: - 状态徽标

struct StatusDot: View {
    let active: Bool
    var color: Color = Theme.success

    var body: some View {
        Circle()
            .fill(active ? color : Theme.inactive.opacity(0.4))
            .frame(width: 7, height: 7)
    }
}
