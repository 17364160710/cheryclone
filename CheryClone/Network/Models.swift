//
//  Models.swift
//  CheryClone
//
//  数据模型。字段名严格对齐 cherycar-173.ipa 的 LoginView / AppStore 成员名，
//  这些名字在逆向中被还原为：phone accessToken refreshToken sdkToken sdkExpire
//  asdId dtspId vin carName plate modelLine channel platform iccid sn cloudrive asc message
//

import Foundation

// MARK: - 登录与凭证

struct LoginCredentials: Codable, Equatable {
    var phone: String = ""
    var accessToken: String = ""
    var refreshToken: String = ""
    /// TSP SDK 令牌，来自 /car-service/v2/car-appsdk/getTspSdkToken
    var sdkToken: String = ""
    /// epoch 秒
    var sdkExpire: Int = 0
    /// 车控用户标识，来自 getTSPInfo
    var asdId: String = ""
    var dtspId: String = ""
    var vin: String = ""
    var carName: String = ""
    var plate: String = ""
    var modelLine: String = ""
    var channel: String = ""
    var platform: String = ""
    var iccid: String = ""
    var sn: String = ""

    /// 短时车控 JWT（对应 jtwToken / jtwUntil）
    var jtwToken: String = ""
    var jtwUntil: Date = .distantPast

    var isLoggedIn: Bool { !accessToken.isEmpty && !vin.isEmpty }
    var hasControlToken: Bool { !jtwToken.isEmpty && jtwUntil > Date() }
    var hasSdkToken: Bool { !sdkToken.isEmpty && (sdkExpire == 0 || Date(timeIntervalSince1970: TimeInterval(sdkExpire)) > Date()) }
}

// MARK: - 车况

enum DoorPhase: String, Codable {
    case closed, opened, moving, unknown
}

enum GlassPhase: String, Codable {
    case closed, ventilating, opened, moving, unknown
}

struct VehicleState: Codable, Equatable {
    var doors: DoorPhase = .unknown
    var windows: GlassPhase = .unknown
    var sunroof: GlassPhase = .unknown
    var trunkOpen: Bool = false
    var hoodOpen: Bool = false
    var lightsOn: Bool = false
    var mirrorsFolded: Bool = false
    var ambientOn: Bool = false

    var engineRunning: Bool = false
    var acPanelOpen: Bool = false
    var airflowOn: Bool = false
    var defrostOn: Bool = false
    var purifyOn: Bool = false
    /// 空调目标温度（℃）
    var temperature: Double = 22
    var fanAngle: Double = 0

    var seatHeatDriver: Bool = false
    var seatHeatPassenger: Bool = false
    var wheelHeat: Bool = false

    // 车况数值
    var mileageKm: Double = 0
    var fuelL: Double = 0
    var elecKwh: Double = 0
    var rangeKm: Double = 0
    var tirePressure: [Double] = []
    var batteryPercent: Double = 0

    // 位置
    var latitude: Double = 0
    var longitude: Double = 0
    var headingDegrees: Double = 0
    var lastUpdated: Date?

    /// 车辆是否在线（最后上线时间）
    var online: Bool = true

    var isEmpty: Bool { lastUpdated == nil }
}

// MARK: - 行程

struct Trip: Identifiable, Codable, Equatable {
    var id: String = UUID().uuidString
    var startTime: Date
    var endTime: Date
    var mileageKm: Double
    var fuelL: Double
    var elecKwh: Double
    var avgSpeed: Double
    var maxSpeed: Double
    /// (lat, lon) 轨迹点
    var points: [TripPoint]

    var duration: TimeInterval { endTime.timeIntervalSince(startTime) }
}

struct TripPoint: Codable, Equatable {
    var lat: Double
    var lon: Double
}

// MARK: - 车控指令

/// 与 cherycar 的 controls.* 磁贴 ID 及官方 Siri Intent 一一对应
enum CarControl: String, CaseIterable, Identifiable, Codable {
    case lock
    case unlock
    case engine
    case air
    case windows
    case windowVentilate
    case sunroof
    case sunroofTilt
    case trunk
    case seatHeat
    case find

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lock:            return "锁车"
        case .unlock:          return "解锁"
        case .engine:          return "启动"
        case .air:             return "空调"
        case .windows:         return "车窗"
        case .windowVentilate: return "通风"
        case .sunroof:         return "天窗"
        case .sunroofTilt:     return "天窗翘起"
        case .trunk:           return "后备箱"
        case .seatHeat:        return "座椅加热"
        case .find:            return "寻车"
        }
    }

    var symbol: String {
        switch self {
        case .lock:            return "lock.fill"
        case .unlock:          return "lock.open.fill"
        case .engine:          return "power"
        case .air:             return "snowflake"
        case .windows:         return "rectangle.split.3x1"
        case .windowVentilate: return "wind"
        case .sunroof:         return "sun.max"
        case .sunroofTilt:     return "arrow.up.to.line"
        case .trunk:           return "car.rear"
        case .seatHeat:        return "seatbelt"
        case .find:            return "light.beacon.max.fill"
        }
    }

    /// 对应 cherycar 的 controlTileOrder 排序键
    var tileID: String { "com.cheryclone.controls.\(rawValue)" }

    /// 是否需要车控 PIN 二次验证（上锁/解锁/后备箱/启动按原版实现均需 PIN）
    var requiresPin: Bool {
        switch self {
        case .lock, .unlock, .engine, .trunk: return true
        case .find, .air, .windows, .windowVentilate, .sunroof, .sunroofTilt, .seatHeat: return false
        }
    }
}

// MARK: - 指令执行状态

enum ControlExecutionState: Equatable {
    case idle
    case executing
    case succeeded(String)
    case failed(String)

    var isRunning: Bool { if case .executing = self { return true }; return false }
}

/// 后端回执（对应 resultCode / seq）
struct ControlReceipt: Codable {
    var seq: String?
    var resultCode: String?
    var message: String?
}

// MARK: - 登录流程状态

enum LoginStep: Equatable {
    case idle
    case sendingCode
    case codeSent(countdown: Int)
    case verifying
    case failed(String)
}
