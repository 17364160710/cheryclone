//
//  ACControlCard.swift
//  CheryClone
//
//  空调卡片。对应 cherycar 的 ACControlCard / ACView / ControlPanelView 的空调分区。
//  字段来自逆向：temperature / fanAngle / defrostOn / purifyOn / airflowOn /
//  seatKey / seatValue / seatHeatDriver / seatHeatPassenger
//

import SwiftUI

struct ACControlCard: View {

    @EnvironmentObject var store: AppStore
    @EnvironmentObject var settings: AppSettings

    @State private var temperature: Double = 22
    @State private var fanAngle: Double = 0
    @State private var defrost = false
    @State private var purify = false
    @State private var seatDriver = false
    @State private var seatPassenger = false
    @State private var loaded = false

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Theme.separator)
                .frame(width: 36, height: 5)
                .padding(.top, 8)

            ScrollView {
                VStack(spacing: 16) {
                    temperatureDial

                    fanRow

                    functionGrid

                    if let s = store.state(for: .air).descriptionText {
                        Text(s)
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 24)
            }
        }
        .background(Theme.pageBG.ignoresSafeArea())
        .onAppear(perform: syncFromStore)
    }

    // MARK: - 温度

    private var temperatureDial: some View {
        VStack(spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(String(format: "%.1f", temperature))
                    .font(.system(size: 54, weight: .light, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .monospacedDigit()
                Text("°C")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
            }

            // 温度滑杆（16.0 - 30.0）
            HStack(spacing: 14) {
                Button { changeTemp(-0.5) } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(Theme.accentSoft))
                }
                .buttonStyle(.plain)

                Slider(value: $temperature, in: 16...30, step: 0.5)
                    .tint(Theme.accent)

                Button { changeTemp(0.5) } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 38, height: 38)
                        .background(Circle().fill(Theme.accentSoft))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 18)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .fill(Theme.cardBG)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.separator, lineWidth: 0.5)
        )
    }

    private func changeTemp(_ delta: Double) {
        temperature = min(30, max(16, temperature + delta))
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        // 车控指令需 PIN 的话交由 store 统一处理
        Task { await store.request(.air) }
    }

    // MARK: - 风量

    private var fanRow: some View {
        HStack(spacing: 10) {
            Image(systemName: "wind")
                .font(.system(size: 14))
                .foregroundStyle(Theme.textSecondary)
            Slider(value: $fanAngle, in: 0...7, step: 1)
                .tint(Theme.accent)
            Text("\(Int(fanAngle))")
                .font(.system(size: 13, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.textSecondary)
                .frame(width: 20)
        }
        .padding(.horizontal, 16)
        .frame(height: 52)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Theme.cardBG)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.separator, lineWidth: 0.5)
        )
    }

    // MARK: - 功能

    private var functionGrid: some View {
        let cols = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)
        return LazyVGrid(columns: cols, spacing: 10) {
            toggleCell("除霜", symbol: "snowflake.circle", on: $defrost) {
                Task { await store.request(.air) }
            }
            toggleCell("空气净化", symbol: "aqi.medium", on: $purify) {
                Task { await store.request(.air) }
            }
            toggleCell("主驾加热", symbol: "car.seat.forward", on: $seatDriver) {
                Task { await store.request(.seatHeat) }
            }
            toggleCell("副驾加热", symbol: "car.seat.forward", on: $seatPassenger) {
                Task { await store.request(.seatHeat) }
            }
            actionCell("通风", symbol: "wind") {
                Task { await store.request(.windowVentilate) }
            }
            actionCell("一键升温", symbol: "thermometer.sun") {
                Task { await store.request(.air) }
            }
        }
    }

    private func toggleCell(_ title: String, symbol: String, on: Binding<Bool>, action: @escaping () -> Void) -> some View {
        Button {
            on.wrappedValue.toggle()
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            VStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .regular))
                    .foregroundStyle(on.wrappedValue ? Theme.accent : Theme.textSecondary)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                    .fill(on.wrappedValue ? Theme.accentSoft : Theme.cardBG)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                    .stroke(on.wrappedValue ? Theme.accent.opacity(0.4) : Theme.separator, lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }

    private func actionCell(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 7) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                    .fill(Theme.cardBG)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.tileRadius, style: .continuous)
                    .stroke(Theme.separator, lineWidth: 0.5)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 同步

    private func syncFromStore() {
        guard !loaded else { return }
        loaded = true
        let v = store.vehicle
        temperature = v.temperature > 0 ? v.temperature : 22
        fanAngle = v.fanAngle
        defrost = v.defrostOn
        purify = v.purifyOn
        seatDriver = v.seatHeatDriver
        seatPassenger = v.seatHeatPassenger
    }
}

// MARK: - 状态文案

extension ControlExecutionState {
    var descriptionText: String? {
        switch self {
        case .succeeded(let t): return t
        case .failed(let t):    return t
        case .executing:        return "指令执行中…"
        case .idle:             return nil
        }
    }
}
