//
//  Endpoints.swift
//  CheryClone
//
//  官方后端端点常量。标注 [已确认] 的条目来自 3.8.7 的 Dart AOT snapshot 且经实测探活；
//  标注 [待抓包] 的条目静态逆向无法还原（路径在运行时拼接或由授权服务下发），
//  通过 AppConfig 注入，未注入时由调用方抛出 EndpointError.notConfigured，
//  UI 侧按车友版的原话呈现「参数待抓包，暂不可用」。
//

import Foundation

// MARK: - 主机

struct Hosts {
    /// 车控网关。实测：任意路径均返回 {"message":"no Route matched with those values"}，
    /// server=elb，属精确路由网关，指令路径需抓包确认。
    static let cloudrive = "https://cloudrivechery.mychery.com:443"

    /// 雄狮智云 Lion Cloud 生产环境
    static let lionCloud = "https://app-lioncloud.mychery.com"

    /// 雄狮智云预发
    static let lionCloudStaging = "https://app-lioncloud-stg.mychery.com"

    /// 统一认证
    static let uaa = "https://uaa2c.chery.cn"

    /// 用户中心 / 车服 API 网关。
    /// 注意：snapshot 中的 mobile-consumer.chery.cn 公网不解析（DNS 失败），
    /// 实测可用的只有 -sapp 变体，39.96.126.204，与 uaa2c 同组。
    static let consumer = "https://mobile-consumer-sapp.chery.cn"

    static let consumerStaging = "https://mobile-consumer-sapp-uat.chery.cn"

    /// TSP 测试环境
    static let tspTest = "https://testnewtsp.mychery.com:31443"
}

// MARK: - 路径
/// 注意：不要叫 Path。同名会遮蔽 SwiftUI.Path，
/// 导致视图里 Path() 被解析成这个枚举而编译失败。

enum APIPath {
    // [已确认] 认证
    static let oauthToken = "/auth/oauth/token"
    static let mobileTokenSecret = "/v1/uaa/mobile/token/secret/app"

    // [已确认] 车控 SDK 令牌 —— 对应 cherycar 的 sdkToken / asdId / dtspId
    static let tspSdkToken = "/car-service/v2/car-appsdk/getTspSdkToken"
    static let tspInfo = "/car-service/v2/car-appsdk/getTSPInfo"
    static let changeControlPassword = "/car-service/v2/car-appsdk/changePassword"

    // [已确认] 车辆
    static let vehicleInfo = "/car-service/car-manage/getTspVehicleInfo"
    static let tspUserInfo = "/car-service/car-manage/getTSPUserinfoV2"
    static let vehiclePermission = "/car-service/v2/car-manage/getVehiclePermissionAuthInfor"
    static let bindVehicle = "/car-service/v2/cars-tsp/vehicleBindPortal"
    static let unbindVehicle = "/car-service/v2/cars-tsp/portalVehicleUnbinding"

    // [已确认] 指令回执
    static let messageList = "/car-service/tsp-message/list"
    static let messageUnread = "/car-service/tsp-message/getUnread"
    static let approveRemoteCheck = "/car-service/tsp-message/approveRemoteCheck"
    static let checkRemoteCheckStatus = "/car-service/tsp-message/checkRomteCheckStatus"

    // [已确认] 蓝牙钥匙
    static let bleAuthAdd = "/car-service/ble-authorized/add"
    static let bleAuthDelete = "/car-service/ble-authorized/delete"
    static let bleAuthStatus = "/car-service/ble-authorized/getAuthorizedRecordStatus"

    // [已确认] 短信与短信验证码登录 —— 实测在 uaa2c.chery.cn 上，不在 consumer 网关
    //
    //   POST https://uaa2c.chery.cn/api/v1/common/mobile/sms
    //     → {"status":400,"error":"slide.verify.failed","message":"Slip verification failed"}
    //       服务端强制滑块校验，需带抓包得到的滑块凭证
    //
    //   POST https://uaa2c.chery.cn/api/v1/uaa/mobile/mobile-code-login
    //     → {"mobile":...} 时报「请输入验证码」，说明 username 字段是 mobile；
    //       验证码字段名试过 code/smsCode/mobileCode/verifyCode/captcha 等均不认，
    //       真实结构待抓包
    static let sendSmsCode = "/api/v1/common/mobile/sms"
    static let verifySmsCode = "/api/v1/uaa/mobile/mobile-code-login"

    // [已确认] 刷新与其它认证端点
    static let refreshToken = "/api/v1/uaa/oauth/refresh-token"
    static let mobileTokenSecret = "/v1/uaa/mobile/token/secret/app"
    static let biometricLogin = "/api/v1/uaa/biometric/login"
    static let forgotPassword = "/api/v1/uaa/password/forgot-password-by-mobile"

    // [待抓包] 车况
    static let vehicleState = ""

    // [待抓包] 行程
    static let tripList = ""

    // [待抓包] 车控指令下发
    static let controlDispatch = ""

    // [待抓包] 指令结果轮询
    static let controlResult = ""
}

// MARK: - 运行时配置

/// 抓包补齐的端点与密钥。填进 AppConfig.swift 或运行时从设置页注入。
struct AppConfig {
    /// 官方 Flutter 客户端的 UA —— 逆向自 cherycar 的伪装串。
    /// 是否沿用取决于服务端校验策略，抓包确认后再决定。
    var userAgent: String = AppConfig.defaultUA

    /// Dart VM 的 UA 尾标，cherycar 同时发送过 Dart/2.19 与 Dart/3.10
    var dartUA: String = "Dart/3.10 (dart:io)"

    /// [待抓包] OAuth 客户端凭据。官方 App 通过 Basic auth 换 token，
    /// /auth/oauth/token 无凭据时返回 {"message":"401.unauthorized"}。
    var oauthClientID: String = ""
    var oauthClientSecret: String = ""

    /// [待抓包] 请求签名所需的 appKey / appSecret（若服务端采用 HMAC 签名）
    var appKey: String = ""
    var appSecret: String = ""

    /// 已确认端点用常量兜底（实测在 uaa2c 上），抓包后可在设置页覆盖
    var sendSmsCodePath: String = APIPath.sendSmsCode
    var verifySmsCodePath: String = APIPath.verifySmsCode
    /// [待抓包] 车况 / 行程 / 车控
    var vehicleStatePath: String = ""
    var tripListPath: String = ""
    var controlDispatchPath: String = ""
    var controlResultPath: String = ""

    /// 车控网关 base（默认 cloudrive，抓包若发现走 lionCloud 则改这里）
    var controlGateway: String = Hosts.cloudrive
    var consumerGateway: String = Hosts.consumer
    /// 认证网关：短信与 mobile-code-login 都在这里，不在 consumer
    var uaaGateway: String = Hosts.uaa

    /// 官方 Flutter 3.10 在 iOS 上的 UA 形态
    static let defaultUA = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) "
        + "AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148"

    /// 端点是否已配置
    var hasLoginEndpoints: Bool { !sendSmsCodePath.isEmpty && !verifySmsCodePath.isEmpty }
    var hasControlEndpoints: Bool { !controlDispatchPath.isEmpty }
    var hasStateEndpoint: Bool { !vehicleStatePath.isEmpty }
    var hasTripEndpoint: Bool { !tripListPath.isEmpty }
}

// MARK: - 错误

enum EndpointError: LocalizedError {
    case notConfigured(String)
    case unauthorized
    case underlying(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured(let what):
            // 对齐车友版原话：参数待抓包，暂不可用
            return "\(what)参数待抓包，暂不可用"
        case .unauthorized:
            return "登录已过期，请重新登录"
        case .underlying(let msg):
            return msg
        }
    }
}

enum APIError: LocalizedError {
    case http(Int, String?)
    case decoding(String)
    case business(code: String, message: String)
    case network(String)

    var errorDescription: String? {
        switch self {
        case .http(let code, let path):
            return "HTTP \(code)" + (path.map { " \($0)" } ?? "")
        case .decoding(let detail):
            return "响应解析失败：\(detail)"
        case .business(let code, let message):
            // 对齐 cherycar 的 resultCode 语义
            return message.isEmpty ? "指令被拒绝 code=\(code)" : "\(message) code=\(code)"
        case .network(let detail):
            return "网络连接失败：\(detail)"
        }
    }
}
