//
//  HomeView.swift
//  CheryClone
//
//  首页。对应 cherycar 的 HomeView + MainShellView 的 home 分支：
//  3D 车模（SceneCarView）+ 车控磁贴（controlTileOrder 排序）+ 车况摘要。
//

import SwiftUI

struct HomeView: View {

    @EnvironmentObject var store: AppStore
    @EnvironmentObject var settings: AppSettings

    @State private var showACPanel = false
    @State private var showControlPanel = false

    private let tilesPerRow = 4

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: Theme.vSpacing) {

                header

                carStage

                quickStatus

                controlTiles

                Spacer().frame(height: 76)
            }
            .padding(.horizontal, Theme.hPadding)
            .padding(.top, 8)
        }
        .background(Theme.pageBG.ignoresSafeArea())
        .refreshable {
            await store.refresh()
        }
        .sheet(isPresented: $showACPanel) {
            ACControlCard()
                .environmentObject(store)
                .environmentObject(settings)
                .presentationDetents([.height(460)])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showControlPanel) {
            ControlPanelView()
                .environmentObject(store)
                .environmentObject(settings)
                .presentationDetents([.medium, .large])
        }
    }

    // MARK: - 顶部

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(settings.displayCarName(real: store.credentials.carName.isEmpty ? "我的奇瑞" : store.credentials.carName))
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)

                HStack(spacing: 6) {
                    StatusDot(active: store.vehicle.online)
                    Text(store.vehicle.online ? "在线" : "离线")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                    Text("·")
                        .foregroundStyle(Theme.textTertiary)
                    Text(lastUpdateText)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            Spacer()

            if store.isRefreshing {
                ProgressView()
                    .scaleEffect(0.85)
            } else {
                Button {
                    Task { await store.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Theme.accentSoft))
                }
                .buttonStyle(.plain)
            }

            Button {
                showControlPanel = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 34, height: 34)
                    .background(Circle().fill(Theme.groupedBG))
            }
            .buttonStyle(.plain)
        }
    }

    private var lastUpdateText: String {
        guard let t = store.vehicle.lastUpdated else { return "最后上线 暂无数据" }
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return "更新 \(f.string(from: t))"
    }

    // MARK: - 3D 舞台

    private var carStage: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .fill(stageBackground)

            // 地面渐隐
            VStack {
                Spacer()
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(settings.background.isDark ? 0.35 : 0.10)],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 90)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))

            CarSceneView(
                paint: settings.paintColor,
                interior: settings.interiorColor,
                rim: settings.rimColor,
                caliper: settings.caliperColor,
                ambient: settings.ambientColor,
                ambientOn: store.vehicle.ambientOn,
                lightCount: settings.lightCount,
                plate: settings.displayPlate(real: store.credentials.plate),
                state: store.vehicle,
                scale: settings.modelScale,
                poseYaw: .constant(settings.poseYaw),
                posePitch: .constant(settings.posePitch)
            )
            .padding(.horizontal, 4)

            // 车模缺失提示（对接真实模型前）
            if store.vehicle.isEmpty {
                VStack {
                    Spacer()
                    Text("暂无状态数据，下拉刷新试试")
                        .font(.system(size: 11))
                        .foregroundStyle(settings.background.isDark ? Color.white.opacity(0.55) : Theme.textTertiary)
                        .padding(.bottom, 10)
                }
            }

            // 空调快入口
            VStack {
                HStack {
                    Spacer()
                    Button {
                        showACPanel = true
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: store.vehicle.acPanelOpen ? "snowflake" : "snowflake")
                                .font(.system(size: 12, weight: .semibold))
                            Text(store.vehicle.acPanelOpen
                                 ? String(format: "%.1f°", store.vehicle.temperature)
                                 : "空调")
                                .font(.system(size: 12, weight: .medium))
                        }
                        .foregroundStyle(store.vehicle.acPanelOpen ? Theme.accent : Theme.textSecondary)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(settings.background.isDark
                                           ? Color.white.opacity(0.14)
                                           : Color.white.opacity(0.85))
                        )
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
            }
            .padding(12)
        }
        .frame(height: 296)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.separator.opacity(0.6), lineWidth: 0.5)
        )
    }

    private var stageBackground: LinearGradient {
        let bg = settings.background
        if bg.isDark {
            return LinearGradient(
                colors: [bg.fallbackColor, bg.fallbackColor.opacity(0.85)],
                startPoint: .topLeading, endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            colors: [bg.fallbackColor, bg.fallbackColor.opacity(0.55)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    // MARK: - 车况摘要

    private var quickStatus: some View {
        HStack(spacing: 0) {
            statusCell(
                symbol: store.vehicle.doors == .opened ? "door.left.hand.open" : "door.left.hand.closed",
                title: "车门",
                value: doorText,
                active: store.vehicle.doors == .opened
            )
            divider
            statusCell(
                symbol: "rectangle.split.3x1",
                title: "车窗",
                value: windowText,
                active: store.vehicle.windows == .opened || store.vehicle.windows == .ventilating
            )
            divider
            statusCell(
                symbol: "sun.max",
                title: "天窗",
                value: sunroofText,
                active: store.vehicle.sunroof == .opened || store.vehicle.sunroof == .ventilating
            )
            divider
            statusCell(
                symbol: "car.rear",
                title: "后备箱",
                value: store.vehicle.trunkOpen ? "已开" : "关闭",
                active: store.vehicle.trunkOpen
            )
            divider
            statusCell(
                symbol: store.vehicle.lightsOn ? "lightbulb.fill" : "lightbulb",
                title: "车灯",
                value: store.vehicle.lightsOn ? "已开" : "关闭",
                active: store.vehicle.lightsOn
            )
        }
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .fill(Theme.cardBG)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.separator, lineWidth: 0.5)
        )
    }

    private var divider: some View {
        Rectangle()
            .fill(Theme.separator)
            .frame(width: 0.5, height: 26)
    }

    private func statusCell(symbol: String, title: String, value: String, active: Bool) -> some View {
        VStack(spacing: 4) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .regular))
                .foregroundStyle(active ? Theme.warning : Theme.textSecondary)
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(Theme.textTertiary)
            Text(value)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(active ? Theme.textPrimary : Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var doorText: String {
        switch store.vehicle.doors {
        case .closed:  return "已锁"
        case .opened:  return "开启"
        case .moving:  return "运动中"
        case .unknown: return "—"
        }
    }

    private var windowText: String {
        switch store.vehicle.windows {
        case .closed:      return "关闭"
        case .opened:      return "全开"
        case .ventilating: return "通风"
        case .moving:      return "运动中"
        case .unknown:     return "—"
        }
    }

    private var sunroofText: String {
        switch store.vehicle.sunroof {
        case .closed:      return "关闭"
        case .opened:      return "打开"
        case .ventilating: return "翘起"
        case .moving:      return "运动中"
        case .unknown:     return "—"
        }
    }

    // MARK: - 车控磁贴

    private var controlTiles: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "远程车控", trailing: "长按「我的-外观」排序")
                .padding(.horizontal, 2)

            let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: tilesPerRow)
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(settings.tileOrder) { control in
                    ControlTile(control: control, state: store.state(for: control)) {
                        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                        Task { await store.request(control) }
                    }
                }
            }
        }
    }
}

// MARK: - 磁贴

struct ControlTile: View {
    let control: CarControl
    let state: ControlExecutionState
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 7) {
                ZStack {
                    if state.isRunning {
                        ProgressView()
                            .scaleEffect(0.7)
                            .frame(height: 22)
                    } else {
                        Image(systemName: iconName)
                            .font(.system(size: 19, weight: .regular))
                            .foregroundStyle(iconColor)
                            .frame(height: 22)
                    }
                }
                Text(control.title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
            .background(
                RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                    .fill(Theme.cardBG)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                    .stroke(borderColor, lineWidth: state.isRunning ? 1.2 : 0.5)
            )
        }
        .buttonStyle(.plain)
        .disabled(state.isRunning)
    }

    private var iconName: String {
        switch state {
        case .succeeded: return "checkmark.circle.fill"
        case .failed:    return "exclamationmark.circle.fill"
        default:         return control.symbol
        }
    }

    private var iconColor: Color {
        switch state {
        case .succeeded: return Theme.success
        case .failed:    return Theme.danger
        default:         return Theme.textPrimary
        }
    }

    private var borderColor: Color {
        switch state {
        case .succeeded: return Theme.success.opacity(0.4)
        case .failed:    return Theme.danger.opacity(0.4)
        case .executing: return Theme.accent.opacity(0.5)
        default:         return Theme.separator
        }
    }
}
