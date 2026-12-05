//
//  AppStore.swift
//  CheryClone
//
//  全局状态。成员与 cherycar 的 AppStore 对齐：
//  _authPassed _isLoggingIn _loginError _isRefreshing _refreshError
//  _unauthorizedMessage _unauthorizedReason _doorPhase _checkin
//  _pinSheetPresented _pinError _pinVerifying _pinVerified
//  _trips _tripsLoading _tripsError _tripsDay _pendingConfirm
//  pendingLock pendingEngine pendingWindow pendingFindCar pendingTrunk
//  pendingSunroof pendingAirOrders lastChannelProbeAt
//
//  统一为：pendingControl 记录待验证 PIN 的指令。
//

import SwiftUI
import Combine
import LocalAuthentication

@MainActor
final class AppStore: ObservableObject {

    // MARK: - 依赖
    let settings = AppSettings()
    private let auth = AuthService()
    private let vehicleSvc = VehicleService()
    private let controlSvc = ControlService()
    private let api = APIClient.shared

    // MARK: - 会话
    @Published var credentials = LoginCredentials()
    @Published var authPassed = false

    // MARK: - 登录
    @Published var isLoggingIn = false
    @Published var loginError: String?
    @Published var loginStep: LoginStep = .idle

    // MARK: - 车况
    @Published var vehicle = VehicleState()
    @Published var isRefreshing = false
    @Published var refreshError: String?
    /// 车门相位时间戳，用于变化动画
    @Published var doorPhaseStamp = Date()

    // MARK: - 授权
    @Published var unauthorizedMessage: String?
    @Published var unauthorizedReason: String?

    // MARK: - 车控
    @Published var controlStates: [CarControl: ControlExecutionState] = [:]
    /// 当前指令的阶段文案（下发中 / 等待执行 / 第几次查询）
    @Published var controlPhase: String = ""
    @Published var pendingControl: CarControl?
    @Published var pinSheetPresented = false
    @Published var pinError: String?
    @Published var pinVerifying = false
    @Published var pinVerified = false
    @Published var pinVerifiedUntil: Date = .distantPast
    @Published var lastChannelProbeAt: Date = .distantPast

    // MARK: - 行程
    @Published var trips: [Trip] = []
    @Published var tripsLoading = false
    @Published var tripsError: String?
    @Published var tripsDay: Date = Date()

    // MARK: - 启动

    init() {
        api.config = AppConfig()
    }

    /// 从钥匙串恢复会话并首次拉取车况
    func bootstrap() async {
        guard let saved = KeychainStore.loadCredentials() else { return }
        credentials = saved
        api.credentials = saved
        authPassed = saved.isLoggedIn
        if saved.isLoggedIn {
            await refresh()
        }
    }

    var isLoggedIn: Bool { authPassed && credentials.isLoggedIn }

    // MARK: - 登录

    func sendCode(phone: String) async {
        loginError = nil
        let trimmed = phone.trimmingCharacters(in: .whitespaces)
        guard trimmed.count == 11, trimmed.allSatisfy(\.isNumber) else {
            loginError = "先填正确的手机号"
            return
        }
        isLoggingIn = true
        loginStep = .sendingCode
        defer { isLoggingIn = false }

        do {
            try await auth.sendSMSCode(phone: trimmed)
            loginStep = .codeSent(countdown: 60)
            countdown()
        } catch {
            loginError = describe(error)
            loginStep = .failed(describe(error))
        }
    }

    private func countdown() {
        Task { [weak self] in
            guard let self else { return }
            for n in stride(from: 59, through: 0, by: -1) {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if case .codeSent = self.loginStep {
                    self.loginStep = .codeSent(countdown: n)
                } else {
                    return
                }
            }
        }
    }

    func login(phone: String, code: String) async {
        loginError = nil
        isLoggingIn = true
        loginStep = .verifying
        defer { isLoggingIn = false }

        do {
            var cred = try await auth.login(phone: phone.trimmingCharacters(in: .whitespacesAndNewlines), code: code)
            api.credentials = cred

            // 取 TSP SDK 令牌
            do {
                let tsp = try await auth.fetchTspSdkToken(vin: cred.vin)
                cred.sdkToken = tsp.token
                cred.sdkExpire = tsp.expire
                cred.asdId = tsp.asdId
                cred.dtspId = tsp.dtspId
            } catch {
                // 令牌失败不阻断登录，退出车控时再提示
                unauthorizedReason = describe(error)
            }

            credentials = cred
            api.credentials = cred
            KeychainStore.saveCredentials(cred)
            KeychainStore.lastPassPhone = cred.phone

            authPassed = cred.isLoggedIn
            loginStep = .idle
            if authPassed {
                await refresh()
            }
        } catch {
            let msg = describe(error)
            loginError = msg
            loginStep = .failed(msg)
        }
    }

    func logout() {
        KeychainStore.clearCredentials()
        KeychainStore.clearPIN()
        credentials = LoginCredentials()
        api.credentials = LoginCredentials()
        authPassed = false
        vehicle = VehicleState()
        trips = []
        controlStates = [:]
        pinVerified = false
        unauthorizedMessage = nil
        unauthorizedReason = nil
    }

    // MARK: - 手动导入凭证

    /// 绕过短信登录：直接导入抓包得到的 token。
    /// 短信接口有服务端滑块校验，纯 API 走不通，这条通道是当前最可靠的上车方式。
    /// 接受形如 {"accessToken":"…","refreshToken":"…","vin":"…"} 或 {"data":{…}} 的 JSON。
    func importCredentials(json: String) -> String? {
        let trimmed = json.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "内容为空" }
        guard let data = trimmed.data(using: .utf8) else { return "文本编码失败" }
        guard let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            return "不是合法的 JSON 对象"
        }
        // 兼容 uaa 的 {status,data:{…}} 包装
        let payload = (obj["data"] as? [String: Any]) ?? obj

        func pick(_ keys: [String]) -> String {
            for k in keys {
                if let v = payload[k] as? String, !v.isEmpty { return v }
                if let n = payload[k] as? Int { return String(n) }
            }
            return ""
        }

        var cred = credentials
        if cred.phone.isEmpty { cred.phone = KeychainStore.lastPassPhone ?? "" }

        let at = pick(["accessToken", "access_token", "token"])
        if !at.isEmpty { cred.accessToken = at }
        let rt = pick(["refreshToken", "refresh_token"])
        if !rt.isEmpty { cred.refreshToken = rt }
        let vin = pick(["vin", "VIN", "defaultVin"])
        if !vin.isEmpty { cred.vin = vin }
        let carName = pick(["carName", "vehicleName", "modelName"])
        if !carName.isEmpty { cred.carName = carName }
        let plate = pick(["plate", "plateNumber", "licensePlate"])
        if !plate.isEmpty { cred.plate = plate }
        let iccid = pick(["iccid", "ICCID"])
        if !iccid.isEmpty { cred.iccid = iccid }

        guard !cred.accessToken.isEmpty else { return "缺少 accessToken" }
        guard !cred.vin.isEmpty else { return "缺少 vin（车辆识别码）" }

        if cred.channel.isEmpty { cred.channel = "cloudrive" }
        if cred.platform.isEmpty { cred.platform = "ios" }

        credentials = cred
        api.credentials = cred
        KeychainStore.saveCredentials(cred)
        authPassed = true
        unauthorizedMessage = nil
        unauthorizedReason = nil
        Task { await refresh() }
        return nil
    }

    /// 凭证 JSON 模板，便于用户对照抓包结果填写
    static let credentialTemplate = """
    {
      "accessToken": "抓包得到的 access_token",
      "refreshToken": "抓包得到的 refresh_token（可留空）",
      "vin": "车辆 VIN",
      "carName": "车辆名称（可留空）",
      "plate": "车牌（可留空）"
    }
    """

    // MARK: - 车况

    func refresh() async {
        guard credentials.isLoggedIn else { return }
        isRefreshing = true
        refreshError = nil
        defer { isRefreshing = false }

        do {
            let s = try await vehicleSvc.fetchState()
            let oldDoor = vehicle.doors
            vehicle = s
            if oldDoor != s.doors { doorPhaseStamp = Date() }
            unauthorizedMessage = nil
            unauthorizedReason = nil
        } catch {
            let msg = describe(error)
            if case EndpointError.unauthorized = error {
                handleUnauthorized(msg)
            } else {
                refreshError = msg
            }
        }
    }

    func loadTrips() async {
        guard credentials.isLoggedIn else { return }
        tripsLoading = true
        tripsError = nil
        defer { tripsLoading = false }
        do {
            let cal = Calendar.current
            let start = cal.date(byAdding: .day, value: -30, to: Date()) ?? Date()
            trips = try await vehicleSvc.fetchTrips(from: start, to: Date())
        } catch {
            let msg = describe(error)
            if case EndpointError.unauthorized = error {
                handleUnauthorized(msg)
            } else {
                tripsError = msg
            }
        }
    }

    // MARK: - 车控

    /// 发起指令。需要 PIN 且未在有效期内时弹窗。
    func request(_ control: CarControl) async {
        guard isLoggedIn else {
            unauthorizedMessage = "尚未登录，请先登录"
            return
        }
        if control.requiresPin && !isPinFresh() {
            pendingControl = control
            pinError = nil
            pinSheetPresented = true
            return
        }
        let pin = control.requiresPin ? resolvePINForSilentUse() : nil
        await execute(control, pin: pin)
    }

    /// PIN 面板确认
    func confirmPIN(_ pin: String) async {
        guard let control = pendingControl else { return }
        guard pin.count >= 4, pin.count <= 8, pin.allSatisfy(\.isNumber) else {
            pinError = "PIN 为 4–8 位数字"
            return
        }
        pinVerifying = true
        pinError = nil
        defer { pinVerifying = false }

        let ok = await execute(control, pin: pin, fromSheet: true)
        if ok {
            pinVerified = true
            pinVerifiedUntil = Date().addingTimeInterval(600)
            // 输对一次保存（对应用户设置里的预存逻辑）
            KeychainStore.savePIN(pin)
            pinSheetPresented = false
            pendingControl = nil
        }
    }

    func cancelPIN() {
        pinSheetPresented = false
        pendingControl = nil
        pinError = nil
    }

    @discardableResult
    private func execute(_ control: CarControl, pin: String?, fromSheet: Bool = false) async -> Bool {
        controlStates[control] = .executing
        controlPhase = "指令下发中…"
        do {
            let receipt = try await controlSvc.dispatch(control, pin: pin, extras: [:]) { [weak self] phase in
                Task { @MainActor in
                    self?.controlPhase = phase
                    self?.lastChannelProbeAt = Date()
                }
            }
            let text = receipt.message ?? "\(control.title)指令已下发"
            controlStates[control] = .succeeded(text)
            // 成功后轻微延迟刷新车况
            Task {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                await refresh()
            }
            return true
        } catch {
            let msg = describe(error)
            controlStates[control] = .failed(msg)
            if fromSheet {
                pinError = msg
            } else {
                unauthorizedMessage = msg
            }
            if case EndpointError.unauthorized = error {
                handleUnauthorized(msg)
            }
            return false
        }
    }

    func state(for control: CarControl) -> ControlExecutionState {
        controlStates[control] ?? .idle
    }

    // MARK: - PIN 策略

    func isPinFresh() -> Bool {
        pinVerified && pinVerifiedUntil > Date()
    }

    /// 后台（小组件/快捷指令）静默执行时使用已保存的 PIN
    private func resolvePINForSilentUse() -> String? {
        KeychainStore.loadPIN()
    }

    /// 面容验证
    func authenticateBiometric() async -> Bool {
        let ctx = LAContext()
        var err: NSError?
        guard ctx.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &err) else {
            return false
        }
        do {
            return try await ctx.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                                localizedReason: "验证面容以控制车辆")
        } catch {
            return false
        }
    }

    /// 面容 + 预存 PIN 走完整个验证
    func biometricThenExecute() async {
        guard let control = pendingControl else { return }
        guard let saved = KeychainStore.loadPIN() else {
            pinError = "面容模式需要已保存的车控密码，请先输入一次"
            return
        }
        let ok = await authenticateBiometric()
        if !ok {
            pinError = "面容验证未通过，可改输密码"
            return
        }
        pinVerifying = true
        defer { pinVerifying = false }
        if await execute(control, pin: saved, fromSheet: true) {
            pinVerified = true
            pinVerifiedUntil = Date().addingTimeInterval(600)
            pinSheetPresented = false
            pendingControl = nil
        }
    }

    // MARK: - 授权失败

    private func handleUnauthorized(_ message: String) {
        authPassed = false
        unauthorizedMessage = message
        unauthorizedReason = message
        // 清掉失效凭证但保留手机号，便于快速重登
        credentials.accessToken = ""
        api.credentials = credentials
        KeychainStore.saveCredentials(credentials)
    }

    // MARK: - 错误文案

    private func describe(_ error: Error) -> String {
        if let e = error as? LocalizedError, let d = e.errorDescription {
            return d
        }
        return (error as NSError).localizedDescription
    }

    // MARK: - 令牌维护

    /// 车控前确保短时令牌有效
    func ensureControlToken() async {
        guard !credentials.hasControlToken else { return }
        do {
            let jwt = try await auth.fetchControlToken()
            credentials.jtwToken = jwt.token
            credentials.jtwUntil = jwt.until
            api.credentials = credentials
        } catch {
            unauthorizedReason = describe(error)
        }
    }
}
