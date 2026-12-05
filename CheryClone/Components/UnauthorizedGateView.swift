//
//  UnauthorizedGateView.swift
//  CheryClone
//
//  未授权拦截页。对应 cherycar 的 UnauthorizedGateView + _unauthorizedReason / _unauthorizedMessage。
//  车友版实测会被服务端识别并要求白名单授权，文案原文：
//  「该手机号未获得授权，请联系管理员」「授权服务暂时联系不上，核对通过后自动进入」
//

import SwiftUI

struct UnauthorizedGateView: View {

    @EnvironmentObject var store: AppStore
    var message: String

    @State private var checking = false

    var body: some View {
        ZStack {
            Theme.pageBG.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer()

                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .fill(Theme.warning.opacity(0.12))
                            .frame(width: 74, height: 74)
                        Image(systemName: "person.badge.shield.checkmark")
                            .font(.system(size: 30, weight: .light))
                            .foregroundStyle(Theme.warning)
                    }

                    VStack(spacing: 8) {
                        Text("账号尚未授权")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)

                        Text(message)
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textSecondary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 20)
                    }

                    VStack(spacing: 10) {
                        Button {
                            checking = true
                            Task {
                                await store.bootstrap()
                                await store.refresh()
                                checking = false
                            }
                        } label: {
                            HStack(spacing: 6) {
                                if checking {
                                    ProgressView().scaleEffect(0.7)
                                }
                                Text(checking ? "正在核对授权…" : "重新核对")
                                    .font(.system(size: 15, weight: .medium))
                            }
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(
                                RoundedRectangle(cornerRadius: 13, style: .continuous)
                                    .fill(Theme.accent)
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(checking)

                        Button {
                            store.logout()
                        } label: {
                            Text("退出登录")
                                .font(.system(size: 14))
                                .foregroundStyle(Theme.textSecondary)
                                .frame(maxWidth: .infinity)
                                .frame(height: 44)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 22)
                }

                Spacer()

                VStack(spacing: 4) {
                    Text("授权服务暂时联系不上时，核对通过后会自动进入")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textTertiary)
                        .multilineTextAlignment(.center)
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 28)
            }
        }
    }
}
