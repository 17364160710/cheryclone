//
//  DetailView.swift
//  CheryClone
//
//  车况详情。对应 cherycar 的 DetailView + VehicleConditionPage：
//  门窗四态、轮胎、续航/能耗、最后上线时间。
//

import SwiftUI

struct DetailView: View {

    @EnvironmentObject var store: AppStore
    @EnvironmentObject var settings: AppSettings

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: Theme.vSpacing) {

                statusOverview

                bodyShellCard

                energyCard

                tireCard

                Spacer().frame(height: 76)
            }
            .padding(.horizontal, Theme.hPadding)
            .padding(.top, 8)
        }
        .background(Theme.pageBG.ignoresSafeArea())
        .refreshable { await store.refresh() }
    }

    // MARK: - 概览

    private var statusOverview: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 5) {
                Text(settings.displayCarName(real: store.credentials.carName.isEmpty ? "我的奇瑞" : store.credentials.carName))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)

                HStack(spacing: 5) {
                    StatusDot(active: store.vehicle.online)
                    Text(store.vehicle.online ? "在线" : "离线")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textSecondary)
                    if !store.credentials.plate.isEmpty {
                        Text("·")
                            .foregroundStyle(Theme.textTertiary)
                        Text(settings.displayPlate(real: store.credentials.plate))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
            }
            Spacer()

            if store.isRefreshing {
                ProgressView().scaleEffect(0.8)
            }
        }
        .padding(.horizontal, 4)
    }

    // MARK: - 车身

    private var bodyShellCard: some View {
        PanelCard {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(title: "车身状态")
                    .frame(maxWidth: .infinity, alignment: .leading)

                let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 4)
                LazyVGrid(columns: cols, spacing: 8) {
                    shellCell("车门", icon: "door.left.hand.closed",
                              value: doorText, active: store.vehicle.doors == .opened)
                    shellCell("车窗", icon: "rectangle.split.3x1",
                              value: windowText,
                              active: store.vehicle.windows == .opened || store.vehicle.windows == .ventilating)
                    shellCell("天窗", icon: "sun.max",
                              value: sunroofText,
                              active: store.vehicle.sunroof == .opened || store.vehicle.sunroof == .ventilating)
                    shellCell("后备箱", icon: "car.rear",
                              value: store.vehicle.trunkOpen ? "已开" : "关闭",
                              active: store.vehicle.trunkOpen)
                    shellCell("引擎盖", icon: "engine.combustion",
                              value: store.vehicle.hoodOpen ? "已开" : "闭合",
                              active: store.vehicle.hoodOpen)
                    shellCell("车灯", icon: "lightbulb",
                              value: store.vehicle.lightsOn ? "已开" : "关闭",
                              active: store.vehicle.lightsOn)
                    shellCell("后视镜", icon: "arrow.left.and.right",
                              value: store.vehicle.mirrorsFolded ? "已折" : "展开",
                              active: store.vehicle.mirrorsFolded)
                    shellCell("氛围灯", icon: "sparkles",
                              value: store.vehicle.ambientOn ? "已开" : "关闭",
                              active: store.vehicle.ambientOn)
                }
            }
        }
    }

    private func shellCell(_ title: String, icon: String, value: String, active: Bool) -> some View {
        VStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 15))
                .foregroundStyle(active ? Theme.warning : Theme.textTertiary)
                .frame(height: 18)
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(Theme.textTertiary)
            Text(value)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(active ? Theme.textPrimary : Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(Theme.groupedBG)
        )
    }

    // MARK: - 能耗

    private var energyCard: some View {
        PanelCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "续航与能耗")
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 0) {
                    metricCell("续航", value: store.vehicle.rangeKm > 0 ? String(format: "%.0f", store.vehicle.rangeKm) : "—", unit: "km")
                    metricDivider
                    metricCell("电量", value: store.vehicle.batteryPercent > 0 ? String(format: "%.0f", store.vehicle.batteryPercent) : "—", unit: "%")
                    metricDivider
                    metricCell("总里程", value: store.vehicle.mileageKm > 0 ? String(format: "%.0f", store.vehicle.mileageKm) : "—", unit: "km")
                }

                if store.vehicle.batteryPercent > 0 {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule()
                                .fill(Theme.groupedBG)
                                .frame(height: 6)
                            Capsule()
                                .fill(batteryColor)
                                .frame(width: geo.size.width * CGFloat(min(1, store.vehicle.batteryPercent / 100)), height: 6)
                        }
                    }
                    .frame(height: 6)
                }
            }
        }
    }

    private var batteryColor: Color {
        let p = store.vehicle.batteryPercent
        if p < 15 { return Theme.danger }
        if p < 30 { return Theme.warning }
        return Theme.success
    }

    private func metricCell(_ title: String, value: String, unit: String) -> some View {
        VStack(spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 20, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
                Text(unit)
                    .font(.system(size: 10))
                    .foregroundStyle(Theme.textTertiary)
            }
            Text(title)
                .font(.system(size: 11))
                .foregroundStyle(Theme.textSecondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(Theme.separator)
            .frame(width: 0.5, height: 28)
    }

    // MARK: - 胎压

    private var tireCard: some View {
        PanelCard {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "胎压", trailing: store.vehicle.tirePressure.isEmpty ? "暂无数据" : "单位 bar")
                    .frame(maxWidth: .infinity, alignment: .leading)

                if store.vehicle.tirePressure.count >= 4 {
                    let positions = ["左前", "右前", "左后", "右后"]
                    let cols = Array(repeating: GridItem(.flexible(), spacing: 8), count: 2)
                    LazyVGrid(columns: cols, spacing: 8) {
                        ForEach(0..<4, id: \.self) { i in
                            VStack(spacing: 3) {
                                Text(positions[i])
                                    .font(.system(size: 10))
                                    .foregroundStyle(Theme.textTertiary)
                                Text(String(format: "%.2f", store.vehicle.tirePressure[i]))
                                    .font(.system(size: 17, weight: .medium, design: .rounded))
                                    .foregroundStyle(tireColor(store.vehicle.tirePressure[i]))
                                    .monospacedDigit()
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 11, style: .continuous)
                                    .fill(Theme.groupedBG)
                            )
                        }
                    }
                } else {
                    EmptyHint(symbol: "circle.dashed", title: "暂无胎压数据",
                              subtitle: "车辆上报后这里会显示四轮胎压")
                }
            }
        }
    }

    private func tireColor(_ v: Double) -> Color {
        if v < 1.9 || v > 2.9 { return Theme.danger }
        if v < 2.1 || v > 2.7 { return Theme.warning }
        return Theme.textPrimary
    }

    // MARK: - 文案

    private var doorText: String {
        switch store.vehicle.doors {
        case .closed: return "已锁"
        case .opened: return "开启"
        case .moving: return "运动中"
        case .unknown: return "—"
        }
    }

    private var windowText: String {
        switch store.vehicle.windows {
        case .closed: return "关闭"
        case .opened: return "全开"
        case .ventilating: return "通风"
        case .moving: return "运动中"
        case .unknown: return "—"
        }
    }

    private var sunroofText: String {
        switch store.vehicle.sunroof {
        case .closed: return "关闭"
        case .opened: return "打开"
        case .ventilating: return "翘起"
        case .moving: return "运动中"
        case .unknown: return "—"
        }
    }
}
