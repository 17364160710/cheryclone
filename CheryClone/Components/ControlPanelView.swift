//
//  ControlPanelView.swift
//  CheryClone
//
//  车控面板。对应 cherycar 的 ControlPanelView 与 controlTileOrder 排序编辑
//  （原版文案：「已选按钮 · 按住 ≡ 拖动整行排序」）。
//  不内嵌导航容器：既可作为 sheet 弹出，也可被 NavigationLink push。
//

import SwiftUI

struct ControlPanelView: View {

    @EnvironmentObject var store: AppStore
    @EnvironmentObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss

    @State private var editing = false

    var body: some View {
        VStack(spacing: 0) {
            header

            List {
                Section {
                    ForEach(settings.tileOrder) { control in
                        controlRow(control)
                    }
                    .onMove { from, to in
                        var order = settings.tileOrder
                        order.move(fromOffsets: from, toOffset: to)
                        settings.setTileOrder(order)
                    }
                } header: {
                    Text("磁贴顺序 · 按住右侧拖动")
                } footer: {
                    Text("顺序会同步到首页与桌面小组件。")
                }

                Section("车辆数据") {
                    dataRow("电量", value: store.vehicle.batteryPercent > 0
                            ? String(format: "%.0f%%", store.vehicle.batteryPercent) : "—")
                    dataRow("续航", value: store.vehicle.rangeKm > 0
                            ? String(format: "%.0f km", store.vehicle.rangeKm) : "—")
                    dataRow("总里程", value: store.vehicle.mileageKm > 0
                            ? String(format: "%.0f km", store.vehicle.mileageKm) : "—")
                    dataRow("剩余油量", value: store.vehicle.fuelL > 0
                            ? String(format: "%.1f L", store.vehicle.fuelL) : "—")
                    dataRow("胎压", value: store.vehicle.tirePressure.isEmpty
                            ? "暂无数据"
                            : store.vehicle.tirePressure.map { String(format: "%.2f", $0) }.joined(separator: " / "))
                }
            }
            .listStyle(.insetGrouped)
            .environment(\.editMode, .constant(editing ? .active : .inactive))
        }
        .background(Theme.pageBG.ignoresSafeArea())
    }

    // MARK: - 头部

    private var header: some View {
        HStack(spacing: 12) {
            Button(editing ? "完成" : "排序") {
                withAnimation(.easeInOut(duration: 0.2)) { editing.toggle() }
            }
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(Theme.accent)

            Spacer()

            Text("车控")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)

            Spacer()

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Theme.groupedBG))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(Theme.pageBG)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.separator)
                .frame(height: 0.5)
        }
    }

    // MARK: - 行

    private func controlRow(_ control: CarControl) -> some View {
        HStack(spacing: 12) {
            Image(systemName: control.symbol)
                .font(.system(size: 16))
                .foregroundStyle(Theme.accent)
                .frame(width: 26)

            VStack(alignment: .leading, spacing: 2) {
                Text(control.title)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textPrimary)
                Text(control.requiresPin ? "执行前需要车控 PIN" : "免 PIN 执行")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }

            Spacer()

            Button {
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                Task { await store.request(control) }
            } label: {
                Text("执行")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Theme.accentSoft))
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 2)
    }

    private func dataRow(_ title: String, value: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 14))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.textSecondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}
