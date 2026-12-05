//
//  ProfileView.swift
//  CheryClone
//
//  我的。对应 cherycar 的 ProfileView + SettingsView 入口。
//  退出登录提示原文：「退出后需要重新短信登录。设置页预存的车控密码会一并清除。」
//

import SwiftUI

struct ProfileView: View {

    @EnvironmentObject var store: AppStore
    @EnvironmentObject var settings: AppSettings

    @State private var showLogoutConfirm = false

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: Theme.vSpacing) {
                accountCard

                entryGroup

                vehicleCard

                Spacer().frame(height: 76)
            }
            .padding(.horizontal, Theme.hPadding)
            .padding(.top, 8)
        }
        .background(Theme.pageBG.ignoresSafeArea())
        .confirmationDialog("确认退出登录？", isPresented: $showLogoutConfirm, titleVisibility: .visible) {
            Button("退出登录", role: .destructive) { store.logout() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("退出后需要重新短信登录。设置页预存的车控密码会一并清除。")
        }
    }

    // MARK: - 账号

    private var accountCard: some View {
        PanelCard {
            HStack(spacing: 14) {
                ZStack {
                    Circle()
                        .fill(Theme.accentSoft)
                        .frame(width: 52, height: 52)
                    Image(systemName: "person.fill")
                        .font(.system(size: 22))
                        .foregroundStyle(Theme.accent)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(maskedPhone)
                        .font(.system(size: 16, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Theme.textPrimary)

                    HStack(spacing: 5) {
                        StatusDot(active: store.credentials.hasSdkToken)
                        Text(store.credentials.hasSdkToken ? "车控凭证已就绪" : "车控凭证未获取")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }

                Spacer()

                if !store.credentials.vin.isEmpty {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text("VIN")
                            .font(.system(size: 9))
                            .foregroundStyle(Theme.textTertiary)
                        Text(String(store.credentials.vin.suffix(6)))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
        }
    }

    private var maskedPhone: String {
        let p = store.credentials.phone
        guard p.count == 11 else { return p.isEmpty ? "未登录" : p }
        return p.prefix(3) + "****" + p.suffix(4)
    }

    // MARK: - 入口

    private var entryGroup: some View {
        VStack(spacing: 0) {
            NavigationLink {
                SettingsView()
                    .environmentObject(store)
                    .environmentObject(settings)
            } label: {
                entryRow("设置", subtitle: "外观 · 车辆 · 车控 · 服务", symbol: "gearshape.fill",
                         color: Theme.textSecondary)
            }
            .buttonStyle(.plain)

            dividerRow

            NavigationLink {
                ControlPanelView()
                    .environmentObject(store)
                    .environmentObject(settings)
            } label: {
                entryRow("车控面板", subtitle: "全部指令与磁贴排序", symbol: "slider.horizontal.3",
                         color: Theme.accent)
            }
            .buttonStyle(.plain)

            dividerRow

            buttonRow("行程记录", subtitle: "近 30 天", symbol: "clock.arrow.circlepath",
                      color: Theme.textSecondary)

            dividerRow

            buttonRow("3D 车模授权", subtitle: "CC BY 4.0 · GARAGISTA", symbol: "car.side.fill",
                      color: Theme.textSecondary)

            dividerRow

            buttonRow("关于", subtitle: appVersion, symbol: "info.circle.fill",
                      color: Theme.textSecondary)
        }
        .background(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .fill(Theme.cardBG)
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .stroke(Theme.separator, lineWidth: 0.5)
        )
    }

    private var dividerRow: some View {
        Divider().padding(.leading, 56)
    }

    private func entryRow(_ title: String, subtitle: String, symbol: String, color: Color) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 15))
                .foregroundStyle(color)
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(Theme.groupedBG)
                )

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.textPrimary)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }

            Spacer()

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.textTertiary)
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .contentShape(Rectangle())
    }

    private func buttonRow(_ title: String, subtitle: String, symbol: String, color: Color) -> some View {
        entryRow(title, subtitle: subtitle, symbol: symbol, color: color)
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "v\(v) (\(b))"
    }

    // MARK: - 车辆

    private var vehicleCard: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "car.fill")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 26, height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(Theme.accentSoft)
                    )

                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.displayCarName(real: store.credentials.carName.isEmpty ? "未绑定车辆" : store.credentials.carName))
                        .font(.system(size: 15))
                        .foregroundStyle(Theme.textPrimary)
                    Text(store.credentials.modelLine.isEmpty
                         ? "登录后自动同步车型"
                         : store.credentials.modelLine)
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textTertiary)
                }
                Spacer()
                if !store.credentials.plate.isEmpty {
                    Text(settings.displayPlate(real: store.credentials.plate))
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(Theme.textSecondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Theme.groupedBG))
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 60)

            dividerRow

            Button(role: .destructive) {
                showLogoutConfirm = true
            } label: {
                Text("退出登录")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Theme.danger)
                    .frame(maxWidth: .infinity)
                    .frame(height: 50)
            }
            .buttonStyle(.plain)
        }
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
