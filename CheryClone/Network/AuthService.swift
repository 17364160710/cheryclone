//
//  AuthService.swift
//  CheryClone
//
//  登录与凭证链。
//  逆向还原的真实顺序（cherycar 的登录提示原文：
//  「使用奇瑞汽车 App 同一手机号登录 · 登录后自动初始化车控凭证」）：
//    1. 手机号 + 短信验证码 → accessToken / refreshToken
//    2. 车辆列表 → vin
//    3. getTspSdkToken → sdkToken / sdkExpire / asdId / dtspId
//    4. 车控前取短时 JWT → jtwToken / jtwUntil
//

import Foundation

final class AuthService {

    private let api = APIClient.shared

    // MARK: - 短信

    func sendSMSCode(phone: String) async throws {
        let cfg = api.config
        guard !cfg.sendSmsCodePath.isEmpty else {
            throw EndpointError.notConfigured("短信验证码接口")
        }
        var req = APIClient.Request("POST", host: cfg.uaaGateway, path: cfg.sendSmsCodePath)
        // 字段名实测为 mobile，传 phone 会返回 user.mobile.invalid
        req.setBody(["mobile": phone, "platform": "ios"])
        req.requiresAuth = false
        _ = try await api.sendRaw(req)
    }

    /// 校验验证码并换取凭证
    func login(phone: String, code: String) async throws -> LoginCredentials {
        let cfg = api.config
        guard !cfg.verifySmsCodePath.isEmpty else {
            throw EndpointError.notConfigured("登录接口")
        }
        var req = APIClient.Request("POST", host: cfg.uaaGateway, path: cfg.verifySmsCodePath)
        req.setBody(["mobile": phone, "code": code, "platform": "ios", "channel": "app"])
        req.requiresAuth = false

        let data = try await api.sendRaw(req)
        let cred = try Self.parseLoginResponse(data, phone: phone)
        guard cred.isLoggedIn else {
            throw APIError.business(code: "LOGIN", message: "车辆列表里没拿到 VIN")
        }
        return cred
    }

    /// uaa 的响应形如 {status, error, message, data:{...}}，
    /// token 与用户信息在 data 里；兼容平铺结构。
    static func parseLoginResponse(_ data: Data, phone: String) throws -> LoginCredentials {
        let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]

        // 业务失败：status 非 0/200 且带 message
        if let status = root["status"] as? Int, status != 0, status != 200,
           let msg = root["message"] as? String, !msg.isEmpty {
            throw APIError.business(code: String(status), message: msg)
        }
        if let err = root["error"] as? String, let msg = root["message"] as? String {
            throw APIError.business(code: err, message: msg)
        }

        let payload = (root["data"] as? [String: Any]) ?? root

        func pick(_ keys: [String]) -> String {
            for k in keys {
                if let v = payload[k] as? String, !v.isEmpty { return v }
                if let n = payload[k] as? Int { return String(n) }
            }
            return ""
        }

        var cred = LoginCredentials()
        cred.phone = phone
        cred.accessToken  = pick(["accessToken", "access_token", "token"])
        cred.refreshToken = pick(["refreshToken", "refresh_token"])
        cred.vin          = pick(["vin", "VIN", "defaultVin"])
        cred.carName      = pick(["carName", "vehicleName", "modelName"])
        cred.plate        = pick(["plate", "plateNumber", "licensePlate"])
        cred.modelLine    = pick(["modelLine", "vehicleModel", "model"])
        cred.iccid        = pick(["iccid", "ICCID"])
        cred.sn           = pick(["sn", "SN", "deviceSn"])
        cred.channel      = pick(["channel"]) 
        cred.platform     = pick(["platform"])
        if cred.channel.isEmpty { cred.channel = "cloudrive" }
        if cred.platform.isEmpty { cred.platform = "ios" }
        return cred
    }

    // MARK: - TSP SDK 令牌

    /// [已确认端点] /car-service/v2/car-appsdk/getTspSdkToken
    func fetchTspSdkToken(vin: String) async throws -> (token: String, expire: Int, asdId: String, dtspId: String) {
        let cfg = api.config
        var req = APIClient.Request("POST", host: cfg.consumerGateway, path: APIPath.tspSdkToken)
        req.setBody(["vin": vin, "platform": "ios"])

        let resp = try await api.send(req, as: TspTokenBody.self)
        guard let token = resp.sdkToken, !token.isEmpty else {
            throw APIError.business(code: "SDK_TOKEN", message: "SDK 令牌响应缺车控用户标识")
        }
        return (token, resp.sdkExpire ?? 0, resp.asdId ?? "", resp.dtspId ?? "")
    }

    /// [已确认端点] /car-service/v2/car-appsdk/getTSPInfo
    func fetchTspInfo(vin: String) async throws -> [String: String] {
        var req = APIClient.Request("POST", host: api.config.consumerGateway, path: APIPath.tspInfo)
        req.setBody(["vin": vin])
        let resp = try await api.send(req, as: [String: FlexValue].self)
        return resp.compactMapValues { $0.stringValue }
    }

    /// [已确认端点] 拉取车辆信息
    func fetchVehicle(vin: String) async throws -> LoginResponseBody {
        var req = APIClient.Request("POST", host: api.config.consumerGateway, path: APIPath.vehicleInfo)
        req.setBody(["vin": vin])
        return try await api.send(req, as: LoginResponseBody.self)
    }

    // MARK: - 车控短时令牌

    /// 取用于车控网关的短时 JWT。
    /// cherycar 的字段是 jtwToken / jtwUntil；过期时间优先从 JWT 的 exp 解析。
    func fetchControlToken() async throws -> (token: String, until: Date) {
        guard !api.credentials.sdkToken.isEmpty else {
            throw APIError.business(code: "NO_SDK", message: "未预存车控凭证，请重新登录")
        }
        var req = APIClient.Request("POST", host: api.config.consumerGateway, path: APIPath.tspInfo)
        req.setBody(["vin": api.credentials.vin, "type": "control"])

        let data = try await api.sendRaw(req)
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]

        let tokenKeys = ["jtwToken", "controlToken", "token", "jwt"]
        var token = ""
        for k in tokenKeys {
            if let v = obj[k] as? String, !v.isEmpty { token = v; break }
        }
        // 可能嵌在 data 里
        if token.isEmpty, let data2 = obj["data"] as? [String: Any] {
            for k in tokenKeys {
                if let v = data2[k] as? String, !v.isEmpty { token = v; break }
            }
        }
        guard !token.isEmpty else {
            throw APIError.business(code: "NO_JWT", message: "车控密码校验没返回令牌")
        }
        let until = APIClient.jwtExpiry(token) ?? Date().addingTimeInterval(600)
        return (token, until)
    }

    // MARK: - 车控公钥

    /// 取车控 PIN 的 RSA 公钥（车友版原文：「获取车控公钥失败：响应里没有公钥」）
    func fetchControlPublicKey() async throws -> SecKey {
        var req = APIClient.Request("POST", host: api.config.consumerGateway, path: APIPath.tspInfo)
        req.setBody(["vin": api.credentials.vin, "type": "publicKey"])

        let data = try await api.sendRaw(req)
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]

        var keyText: String?
        for k in ["publicKey", "pubKey", "rsaPublicKey", "key"] {
            if let v = obj[k] as? String { keyText = v; break }
        }
        if keyText == nil, let d = obj["data"] as? [String: Any] {
            for k in ["publicKey", "pubKey", "rsaPublicKey", "key"] {
                if let v = d[k] as? String { keyText = v; break }
            }
        }
        guard let text = keyText, let key = ControlCrypto.rsaPublicKey(from: text) else {
            throw APIError.business(code: "NO_PUBKEY", message: "获取车控公钥失败")
        }
        return key
    }

    /// [已确认端点] 设置车控密码
    func changeControlPassword(old: String, new: String) async throws {
        guard let pubKey = try? await fetchControlPublicKey() else {
            throw APIError.business(code: "NO_PUBKEY", message: "PIN 加密失败")
        }
        guard let encOld = ControlCrypto.encryptPIN(old, with: pubKey),
              let encNew = ControlCrypto.encryptPIN(new, with: pubKey) else {
            throw APIError.business(code: "PIN_ENC", message: "PIN 加密失败")
        }
        var req = APIClient.Request("POST", host: api.config.consumerGateway, path: APIPath.changeControlPassword)
        req.setBody(["oldPassword": encOld, "newPassword": encNew, "vin": api.credentials.vin])
        _ = try await api.sendRaw(req)
    }
}

// MARK: - 响应体

struct LoginResponseBody: Decodable {
    var accessToken: String?
    var refreshToken: String?
    var vin: String?
    var carName: String?
    var plate: String?
    var modelLine: String?
    var iccid: String?
    var sn: String?
    var channel: String?
    var platform: String?

    enum CodingKeys: String, CodingKey {
        case accessToken, refreshToken, vin, carName, plate, modelLine, iccid, sn, channel, platform
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        accessToken = LoginResponseBody.str(c, .accessToken)
        refreshToken = LoginResponseBody.str(c, .refreshToken)
        vin = LoginResponseBody.str(c, .vin)
        carName = LoginResponseBody.str(c, .carName)
        plate = LoginResponseBody.str(c, .plate)
        modelLine = LoginResponseBody.str(c, .modelLine)
        iccid = LoginResponseBody.str(c, .iccid)
        sn = LoginResponseBody.str(c, .sn)
        channel = LoginResponseBody.str(c, .channel)
        platform = LoginResponseBody.str(c, .platform)
    }

    init() {}

    static func str(_ c: KeyedDecodingContainer<CodingKeys>, _ k: CodingKeys) -> String? {
        if let s = try? c.decodeIfPresent(String.self, forKey: k) { return s }
        if let i = try? c.decodeIfPresent(Int.self, forKey: k) { return String(i) }
        return nil
    }
}

struct TspTokenBody: Decodable {
    var sdkToken: String?
    var sdkExpire: Int?
    var asdId: String?
    var dtspId: String?

    enum CodingKeys: String, CodingKey { case sdkToken, sdkExpire, asdId, dtspId }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sdkToken = try? c.decodeIfPresent(String.self, forKey: .sdkToken)
        if sdkExpire == nil {
            sdkExpire = try? c.decodeIfPresent(Int.self, forKey: .sdkExpire)
        }
        if sdkExpire == nil, let s = try? c.decodeIfPresent(String.self, forKey: .sdkExpire) {
            sdkExpire = Int(s)
        }
        asdId = try? c.decodeIfPresent(String.self, forKey: .asdId)
        dtspId = try? c.decodeIfPresent(String.self, forKey: .dtspId)
    }
}

/// 兼容字符串/数字混用的字段
struct FlexValue: Decodable {
    var stringValue: String

    init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if let s = try? c.decode(String.self) { stringValue = s; return }
        if let i = try? c.decode(Int.self) { stringValue = String(i); return }
        if let d = try? c.decode(Double.self) { stringValue = String(d); return }
        if let b = try? c.decode(Bool.self) { stringValue = b ? "1" : "0"; return }
        stringValue = ""
    }
}
