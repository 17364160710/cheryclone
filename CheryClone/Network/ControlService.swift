//
//  ControlService.swift
//  CheryClone
//
//  远程车控下发。
//  协议形态来自 cherycar 的字符串证据：
//    「全部控制经雄狮智云 cloudrive 通道下发（与官方 App 相同通道），请求带登录凭证与签名校验」
//    「指令没返回 seq: 」「执行结果未确认（result=」「车辆拒绝了指令 code=」
//  即：加密 PIN → 下发 → 拿 seq → 轮询结果 → resultCode 判定。
//

import Foundation
import Security

final class ControlService {

    private let api = APIClient.shared
    private let auth = AuthService()

    /// 指令下发 + 结果轮询
    func dispatch(
        _ control: CarControl,
        pin: String?,
        extras: [String: String] = [:],
        onState: @escaping (String) -> Void
    ) async throws -> ControlReceipt {

        let cfg = api.config
        guard !cfg.controlDispatchPath.isEmpty else {
            throw EndpointError.notConfigured("车控指令")
        }

        // 1) 短时令牌
        if !api.credentials.hasControlToken {
            onState("正在获取车控凭证…")
            let jwt = try await auth.fetchControlToken()
            api.credentials.jtwToken = jwt.token
            api.credentials.jtwUntil = jwt.until
        }

        // 2) PIN 加密
        var payload: [String: Any] = [
            "vin": api.credentials.vin,
            "cmd": cmdName(for: control),
            "channel": "cloudrive",
            "platform": "ios",
        ]
        for (k, v) in extras { payload[k] = v }

        if control.requiresPin {
            guard let pin = pin, !pin.isEmpty else {
                throw APIError.business(code: "NO_PIN", message: "需要输入车控密码")
            }
            onState("正在验证车控密码…")
            let pubKey = try await auth.fetchControlPublicKey()
            guard let enc = ControlCrypto.encryptPIN(pin, with: pubKey) else {
                throw APIError.business(code: "PIN_ENC", message: "指令加密失败")
            }
            payload["pin"] = enc
            payload["pwd"] = enc
        }

        // 3) 下发
        onState("指令下发中…")
        var req = APIClient.Request("POST", host: cfg.controlGateway, path: cfg.controlDispatchPath)
        req.body = APIClient.AnyEncodable(AnyJSON(payload))
        req.timeout = 15

        let data = try await api.sendRaw(req)
        let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let inner = (obj["data"] as? [String: Any]) ?? obj

        guard let seq = seqValue(inner) else {
            throw APIError.business(code: "NO_SEQ", message: "指令没返回 seq")
        }

        // 4) 轮询结果
        onState("指令已下发，等待车辆执行…")
        return try await pollResult(seq: seq, onState: onState)
    }

    // MARK: - 结果轮询

    private func pollResult(
        seq: String,
        onState: @escaping (String) -> Void
    ) async throws -> ControlReceipt {

        let cfg = api.config
        // 结果查询路径未配置时，按下发即成功处理（官方多数车型是异步回执）
        guard !cfg.controlResultPath.isEmpty else {
            return ControlReceipt(seq: seq, resultCode: "0", message: "指令已下发")
        }

        let deadline = Date().addingTimeInterval(20)
        var attempt = 0
        while Date() < deadline {
            attempt += 1
            var req = APIClient.Request("GET", host: cfg.controlGateway, path: cfg.controlResultPath)
            req.query = ["seq": seq, "vin": api.credentials.vin]
            req.timeout = 10

            if let data = try? await api.sendRaw(req),
               let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
                let inner = (obj["data"] as? [String: Any]) ?? obj
                let code = stringValue(inner["resultCode"]) ?? stringValue(inner["code"]) ?? ""
                let phase = stringValue(inner["phase"]) ?? stringValue(inner["status"]) ?? ""

                // 已出终态
                if !code.isEmpty && code != "0" && code != "200" {
                    throw APIError.business(code: code, message: stringValue(inner["message"]) ?? "车辆拒绝了指令")
                }
                if phase == "success" || phase == "succeeded" {
                    return ControlReceipt(seq: seq, resultCode: code.isEmpty ? "0" : code,
                                          message: stringValue(inner["message"]))
                }
                if phase == "failed" {
                    throw APIError.business(code: code, message: stringValue(inner["message"]) ?? "执行失败")
                }
            }
            onState("执行中…（第 \(attempt) 次查询）")
            try? await Task.sleep(nanoseconds: 1_200_000_000)
        }
        return ControlReceipt(seq: seq, resultCode: nil, message: "执行结果未确认")
    }

    // MARK: - 字段提取

    private func seqValue(_ dict: [String: Any]) -> String? {
        for k in ["seq", "seqNo", "sequence", "commandSeq", "requestId"] {
            if let s = stringValue(dict[k]), !s.isEmpty { return s }
        }
        return nil
    }

    private func stringValue(_ any: Any?) -> String? {
        if let s = any as? String { return s }
        if let i = any as? Int { return String(i) }
        if let d = any as? Double { return String(Int(d)) }
        return nil
    }

    /// 指令名。默认取枚举 rawValue，抓包确认后可在此覆盖为服务端真实 cmd 值。
    private func cmdName(for control: CarControl) -> String {
        switch control {
        case .lock:            return "lock"
        case .unlock:          return "unlock"
        case .engine:          return "engine"
        case .air:             return "air"
        case .windows:         return "window"
        case .windowVentilate: return "ventilate"
        case .sunroof:         return "sunroofOpen"
        case .sunroofTilt:     return "sunroofTilt"
        case .trunk:           return "trunk"
        case .seatHeat:        return "seatHeat"
        case .find:            return "find"
        }
    }
}

/// 便捷 Encodable 包装（把 [String: Any] 交给 JSONEncoder）
struct AnyJSON: Encodable {
    private let value: [String: Any]
    init(_ value: [String: Any]) { self.value = value }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: DynamicKey.self)
        for (k, v) in value {
            let key = DynamicKey(stringValue: k)!
            if let s = v as? String {
                try c.encode(s, forKey: key)
            } else if let i = v as? Int {
                try c.encode(i, forKey: key)
            } else if let d = v as? Double {
                try c.encode(d, forKey: key)
            } else if let b = v as? Bool {
                try c.encode(b, forKey: key)
            } else if let nested = v as? [String: Any] {
                try c.encode(AnyJSON(nested), forKey: key)
            } else {
                try c.encodeNil(forKey: key)
            }
        }
    }

    struct DynamicKey: CodingKey {
        var stringValue: String
        var intValue: Int?
        init?(stringValue: String) { self.stringValue = stringValue; self.intValue = nil }
        init?(intValue: Int) { self.stringValue = String(intValue); self.intValue = intValue }
    }
}
