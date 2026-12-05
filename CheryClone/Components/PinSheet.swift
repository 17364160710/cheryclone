//
//  PinSheet.swift
//  CheryClone
//
//  车控 PIN 面板。对应 cherycar 的 PinSheet：
//  「输入车控 PIN」「与官方 App 相同的车控密码 · 只在本机内存中使用」
//  「PIN 为 4–8 位数字」以及面容验证分支。
//

import SwiftUI

struct PinSheet: View {

    @EnvironmentObject var store: AppStore
    @EnvironmentObject var settings: AppSettings

    @State private var digits: String = ""
    @FocusState private var keyboardFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Theme.separator)
                .frame(width: 36, height: 5)
                .padding(.top, 8)

            ScrollView {
                VStack(spacing: 18) {
                    header

                    pinField

                    if let err = store.pinError {
                        errorText(err)
                    }

                    actionRow

                    Spacer(minLength: 6)
                }
                .padding(.horizontal, 22)
                .padding(.top, 16)
            }
        }
        .background(Theme.pageBG.ignoresSafeArea())
        .onAppear {
            if store.settings.verifyMethod == .biometric {
                Task { await store.biometricThenExecute() }
            } else {
                keyboardFocused = true
            }
        }
    }

    // MARK: - 头部

    private var header: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle()
                    .fill(Theme.accentSoft)
                    .frame(width: 52, height: 52)
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(Theme.accent)
            }

            Text("输入车控 PIN")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)

            if let control = store.pendingControl {
                Text("即将执行 · \(control.title)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.accent)
            }

            Text("与官方 App 相同的车控密码 · 只在本机内存中使用")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textTertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 输入

    private var pinField: some View {
        VStack(spacing: 12) {
            ZStack {
                HStack(spacing: 14) {
                    ForEach(0..<max(4, digits.count + 1), id: \.self) { i in
                        Circle()
                            .fill(i < digits.count ? Theme.accent : Theme.separator)
                            .frame(width: 11, height: 11)
                    }
                }
                .frame(height: 44)

                // 隐藏输入框承接键盘
                TextField("", text: $digits)
                    .keyboardType(.numberPad)
                    .focused($keyboardFocused)
                    .opacity(0.01)
                    .frame(width: 1, height: 1)
                    .onChange(of: digits) { value in
                        let clean = String(value.filter(\.isNumber).prefix(8))
                        if clean != value { digits = clean }
                    }
            }
            .frame(height: 40)

            if store.pinVerifying {
                HStack(spacing: 6) {
                    ProgressView().scaleEffect(0.7)
                    Text("正在验证车控密码…")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }
            } else {
                Text("PIN 为 4–8 位数字")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .padding(.vertical, 14)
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

    private func errorText(_ msg: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 11))
            Text(msg)
                .font(.system(size: 12))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.danger)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Theme.danger.opacity(0.09))
        )
    }

    // MARK: - 操作

    private var actionRow: some View {
        VStack(spacing: 10) {
            Button {
                keyboardFocused = false
                Task { await store.confirmPIN(digits) }
            } label: {
                Text("确认")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 48)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(digits.count >= 4 ? Theme.accent : Theme.accent.opacity(0.35))
                    )
            }
            .buttonStyle(.plain)
            .disabled(digits.count < 4 || store.pinVerifying)

            HStack(spacing: 10) {
                Button {
                    Task { await store.biometricThenExecute() }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "faceid")
                            .font(.system(size: 13))
                        Text("面容")
                            .font(.system(size: 13))
                    }
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 40)
                    .background(
                        RoundedRectangle(cornerRadius: 11, style: .continuous)
                            .fill(Theme.groupedBG)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    store.cancelPIN()
                } label: {
                    Text("取消")
                        .font(.system(size: 13))
                        .foregroundStyle(Theme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .fill(Theme.groupedBG)
                        )
                }
                .buttonStyle(.plain)
            }

            Text("PIN 永不写入存储，验证后约 10 分钟内免重复输入")
                .font(.system(size: 10))
                .foregroundStyle(Theme.textTertiary)
                .padding(.top, 2)
        }
    }
}
