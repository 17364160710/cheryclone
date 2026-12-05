//
//  LoginView.swift
//  CheryClone
//
//  登录页。文案与 cherycar 的 LoginView / __cstring 原文一致：
//  「请输入手机号」「请输入验证码」「先填正确的手机号」「验证码已发送」
//  「使用奇瑞汽车 App 同一手机号登录 · 登录后自动初始化车控凭证」
//

import SwiftUI

struct LoginView: View {

    @EnvironmentObject var store: AppStore

    @State private var phone: String = ""
    @State private var code: String = ""
    @FocusState private var focused: Field?
    @State private var agreed = true

    private enum Field { case phone, code }

    var body: some View {
        ZStack {
            backgroundLayer

            ScrollView {
                VStack(spacing: 0) {
                    Spacer().frame(height: 70)

                    brandBlock

                    Spacer().frame(height: 44)

                    formBlock

                    Spacer().frame(height: 22)

                    submitButton

                    if let err = store.loginError {
                        errorBlock(err)
                    }

                    Spacer().frame(height: 30)

                    agreementRow

                    Spacer(minLength: 40)

                    footerHint
                }
                .padding(.horizontal, 26)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear {
            if phone.isEmpty, let last = KeychainStore.lastPassPhone {
                phone = last
            }
        }
    }

    // MARK: - 背景

    private var backgroundLayer: some View {
        LinearGradient(
            colors: [Color(red: 0.06, green: 0.16, blue: 0.17),
                     Color(red: 0.10, green: 0.30, blue: 0.29)],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
        .overlay(
            Circle()
                .fill(Color(red: 0.16, green: 0.52, blue: 0.46).opacity(0.28))
                .frame(width: 380, height: 380)
                .blur(radius: 90)
                .offset(x: 120, y: -160)
        )
    }

    // MARK: - 品牌

    private var brandBlock: some View {
        VStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(.white.opacity(0.10))
                    .frame(width: 74, height: 74)
                Image(systemName: "car.side.fill")
                    .font(.system(size: 34, weight: .light))
                    .foregroundStyle(.white)
            }

            Text("瑞云智行")
                .font(.system(size: 25, weight: .semibold))
                .foregroundStyle(.white)

            Text("雄狮智云 · 远程车控")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.55))
                .tracking(1.2)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 表单

    private var formBlock: some View {
        VStack(spacing: 14) {
            // 手机号
            HStack(spacing: 10) {
                Image(systemName: "iphone")
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(width: 20)

                TextField("", text: $phone, prompt: Text("请输入手机号").foregroundColor(.white.opacity(0.38)))
                    .keyboardType(.numberPad)
                    .textContentType(.telephoneNumber)
                    .focused($focused, equals: .phone)
                    .foregroundStyle(.white)
                    .font(.system(size: 16))
                    .onChange(of: phone) { value in
                        // iOS 16 可用重载；限制 11 位数字
                        let digits = value.filter(\.isNumber)
                        if digits != value || digits.count > 11 {
                            phone = String(digits.prefix(11))
                        }
                    }
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.white.opacity(0.09))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(focused == .phone ? Color.white.opacity(0.4) : Color.clear, lineWidth: 1)
            )

            // 验证码
            HStack(spacing: 10) {
                Image(systemName: "number")
                    .font(.system(size: 15))
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(width: 20)

                TextField("", text: $code, prompt: Text("请输入验证码").foregroundColor(.white.opacity(0.38)))
                    .keyboardType(.numberPad)
                    .textContentType(.oneTimeCode)
                    .focused($focused, equals: .code)
                    .foregroundStyle(.white)
                    .font(.system(size: 16))
                    .onChange(of: code) { value in
                        let digits = value.filter(\.isNumber)
                        if digits != value || digits.count > 6 {
                            code = String(digits.prefix(6))
                        }
                    }

                sendCodeButton
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(.white.opacity(0.09))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(focused == .code ? Color.white.opacity(0.4) : Color.clear, lineWidth: 1)
            )

            Text("使用奇瑞汽车 App 同一手机号登录 · 登录后自动初始化车控凭证")
                .font(.system(size: 11))
                .foregroundStyle(.white.opacity(0.42))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 2)
        }
    }

    private var sendCodeButton: some View {
        Button {
            focused = nil
            Task { await store.sendCode(phone: phone) }
        } label: {
            Group {
                if case .sendingCode = store.loginStep {
                    ProgressView()
                        .scaleEffect(0.7)
                        .tint(.white)
                } else if case .codeSent(let n) = store.loginStep, n > 0 {
                    Text("\(n)s")
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.5))
                } else {
                    Text("获取验证码")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.accent)
                }
            }
            .frame(width: 84, height: 34)
            .background(
                Capsule().fill(Color.white.opacity(0.92))
            )
        }
        .buttonStyle(.plain)
        .disabled(phone.count != 11 || store.isLoggingIn)
        .opacity(phone.count == 11 ? 1 : 0.45)
    }

    // MARK: - 提交

    private var submitButton: some View {
        Button {
            focused = nil
            Task { await store.login(phone: phone, code: code) }
        } label: {
            HStack {
                if store.isLoggingIn {
                    ProgressView().scaleEffect(0.75).tint(.white)
                } else {
                    Text("登录")
                        .font(.system(size: 16, weight: .semibold))
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(canSubmit ? Theme.accent : Color.white.opacity(0.16))
            )
        }
        .buttonStyle(.plain)
        .disabled(!canSubmit || store.isLoggingIn)
    }

    private var canSubmit: Bool {
        phone.count == 11 && code.count >= 4 && agreed
    }

    // MARK: - 错误

    private func errorBlock(_ msg: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.circle.fill")
                .font(.system(size: 12))
            Text(msg)
                .font(.system(size: 12))
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color(red: 1.0, green: 0.62, blue: 0.58))
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(red: 0.85, green: 0.22, blue: 0.20).opacity(0.18))
        )
        .padding(.top, 12)
    }

    // MARK: - 协议

    private var agreementRow: some View {
        Button {
            agreed.toggle()
        } label: {
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: agreed ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 14))
                    .foregroundStyle(agreed ? Theme.accent : .white.opacity(0.4))
                Text("已阅读并同意《用户协议》与《隐私政策》")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.5))
                Spacer(minLength: 0)
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - 页脚

    private var footerHint: some View {
        VStack(spacing: 6) {
            Text("凭证仅保存在本机钥匙串，退出登录即清除")
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.3))
        }
        .padding(.bottom, 20)
    }
}
