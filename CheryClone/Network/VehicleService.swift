//
//  VehicleService.swift
//  CheryClone
//
//  车况与行程查询。服务端字段名静态逆向不可得（路径与键由授权服务/运行时决定），
//  因此解析层写成多键名容错：同一语义尝试若干常见键，命中即取。
//  这样抓包拿到真实字段后，只需在别名表里补一条，不用改逻辑。
//

import Foundation

final class VehicleService {

    private let api = APIClient.shared

    // MARK: - 车况

    func fetchState() async throws -> VehicleState {
        let cfg = api.config
        guard !cfg.vehicleStatePath.isEmpty else {
            throw EndpointError.notConfigured("车况接口")
        }
        var req = APIClient.Request("POST", host: cfg.consumerGateway, path: cfg.vehicleStatePath)
        req.setBody(["vin": api.credentials.vin])

        let data = try await api.sendRaw(req)
        let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let body = (root["data"] as? [String: Any]) ?? (root["body"] as? [String: Any]) ?? root
        return parseState(body)
    }

    private func parseState(_ d: [String: Any]) -> VehicleState {
        var s = VehicleState()

        s.doors = doorPhase(pick(d, ["doorPhase", "doorStatus", "doors", "door"]))
        s.windows = glassPhase(pick(d, ["windowPhase", "windowStatus", "windows", "winStatus"]))
        s.sunroof = glassPhase(pick(d, ["sunroofPhase", "sunroofStatus", "sunroof", "sunRoofStatus"]))

        s.trunkOpen = bool(pick(d, ["trunkOpen", "trunk", "tailGateOpen", "backDoorOpen"]))
        s.hoodOpen = bool(pick(d, ["hoodOpen", "engineHood", "frontHood"]))
        s.lightsOn = bool(pick(d, ["lightsOn", "lightStatus", "headLamp", "lampStatus"]))
        s.mirrorsFolded = bool(pick(d, ["mirrorsFolded", "mirrorFold", "rearviewFold"]))
        s.ambientOn = bool(pick(d, ["ambientOn", "ambientLight", "atmosphereOn"]))

        s.engineRunning = bool(pick(d, ["engineRunning", "engineStatus", "engine", "powerStatus"]))
        s.acPanelOpen = bool(pick(d, ["acPanelOpen", "acStatus", "airConditioner", "climateOn"]))
        s.airflowOn = bool(pick(d, ["airflowOn", "fanStatus", "blowOn"]))
        s.defrostOn = bool(pick(d, ["defrostOn", "defrost", "defogOn"]))
        s.purifyOn = bool(pick(d, ["purifyOn", "airPurify", "purifierOn"]))
        s.temperature = number(pick(d, ["temperature", "temp", "acTemp", "setTemp"])) ?? 22
        s.fanAngle = number(pick(d, ["fanAngle", "fanLevel", "fanSpeed"])) ?? 0

        s.seatHeatDriver = bool(pick(d, ["seatHeatDriver", "driverSeatHeat", "seatHeatLeft"]))
        s.seatHeatPassenger = bool(pick(d, ["seatHeatPassenger", "passengerSeatHeat", "seatHeatRight"]))
        s.wheelHeat = bool(pick(d, ["wheelHeat", "steeringWheelHeat"]))

        s.mileageKm = number(pick(d, ["mileageKm", "mileage", "odometer", "totalMileage"])) ?? 0
        s.fuelL = number(pick(d, ["fuelL", "fuel", "oilMass", "fuelLevel"])) ?? 0
        s.elecKwh = number(pick(d, ["elecKwh", "battery", "soc", "elecLevel"])) ?? 0
        s.rangeKm = number(pick(d, ["rangeKm", "endurance", "remainRange", "cruisingRange"])) ?? 0
        s.batteryPercent = number(pick(d, ["batteryPercent", "batterySoc", "socPercent"])) ?? 0

        if let lat = number(pick(d, ["latitude", "lat"])),
           let lon = number(pick(d, ["longitude", "lon", "lng"])) {
            s.latitude = lat
            s.longitude = lon
        }
        s.headingDegrees = number(pick(d, ["headingDegrees", "heading", "direction"])) ?? 0

        if let t = pick(d, ["lastUpdated", "updateTime", "reportTime", "gpsTime", "lastOnlineTime"]) {
            s.lastUpdated = Self.date(from: t)
        } else {
            s.lastUpdated = Date()
        }

        if s.lastUpdated == nil {
            s.online = false
        }

        if let tires = pick(d, ["tirePressure", "tirePressures", "tires"]) as? [Any] {
            s.tirePressure = tires.compactMap { number($0) }
        }
        return s
    }

    // MARK: - 行程

    func fetchTrips(from: Date? = nil, to: Date? = nil) async throws -> [Trip] {
        let cfg = api.config
        guard !cfg.tripListPath.isEmpty else {
            throw EndpointError.notConfigured("行程接口")
        }
        var req = APIClient.Request("POST", host: cfg.consumerGateway, path: cfg.tripListPath)
        var payload: [String: Any] = ["vin": api.credentials.vin]
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"
        if let f = from { payload["startDate"] = df.string(from: f) }
        if let t = to { payload["endDate"] = df.string(from: t) }
        req.body = APIClient.AnyEncodable(AnyJSON(payload))

        let data = try await api.sendRaw(req)
        let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let body = (root["data"] as? [String: Any]) ?? root
        let list = (body["list"] as? [Any]) ?? (body["trips"] as? [Any]) ?? (root["data"] as? [Any]) ?? []
        return list.compactMap { parseTrip($0 as? [String: Any] ?? [:]) }
    }

    private func parseTrip(_ d: [String: Any]) -> Trip? {
        guard let st = pick(d, ["startTime", "beginTime", "start"]).flatMap(Self.date(from:)),
              let et = pick(d, ["endTime", "stopTime", "end"]).flatMap(Self.date(from:)) else {
            return nil
        }
        var t = Trip(startTime: st, endTime: et,
                     mileageKm: number(pick(d, ["mileageKm", "mileage", "distance"])) ?? 0,
                     fuelL: number(pick(d, ["fuelL", "fuel", "oilCost"])) ?? 0,
                     elecKwh: number(pick(d, ["elecKwh", "electricity", "elecCost"])) ?? 0,
                     avgSpeed: number(pick(d, ["avgSpeed", "averageSpeed"])) ?? 0,
                     maxSpeed: number(pick(d, ["maxSpeed", "topSpeed"])) ?? 0,
                     points: [])
        if let raw = pick(d, ["points", "track", "trackPoints", "gpsList"]) as? [Any] {
            t.points = raw.compactMap { p -> TripPoint? in
                guard let pd = p as? [String: Any],
                      let lat = number(pick(pd, ["lat", "latitude"])),
                      let lon = number(pick(pd, ["lon", "lng", "longitude"])) else { return nil }
                return TripPoint(lat: lat, lon: lon)
            }
        }
        if let id = pick(d, ["tripId", "id"]) as? String { t.id = id }
        return t
    }

    // MARK: - 字段容错

    private func pick(_ d: [String: Any], _ keys: [String]) -> Any? {
        for k in keys {
            if let v = d[k], !(v is NSNull) { return v }
        }
        // 大小写不敏感兜底
        let lower = Dictionary(uniqueKeysWithValues: d.map { ($0.key.lowercased(), $0.value) })
        for k in keys {
            if let v = lower[k.lowercased()], !(v is NSNull) { return v }
        }
        return nil
    }

    private func number(_ v: Any?) -> Double? {
        if let d = v as? Double { return d }
        if let i = v as? Int { return Double(i) }
        if let s = v as? String { return Double(s.replacingOccurrences(of: ",", with: "")) }
        if let b = v as? Bool { return b ? 1 : 0 }
        return nil
    }

    private func bool(_ v: Any?) -> Bool {
        if let b = v as? Bool { return b }
        if let i = v as? Int { return i != 0 }
        if let s = v as? String {
            let l = s.lowercased()
            return l == "1" || l == "true" || l == "on" || l == "open" || l == "opened" || l == "running"
        }
        return false
    }

    private func doorPhase(_ v: Any?) -> DoorPhase {
        guard let s = (v as? String)?.lowercased() else {
            return bool(v) ? .opened : .unknown
        }
        if s.contains("clos") { return .closed }
        if s.contains("mov") { return .moving }
        if s.contains("open") || s.contains("unlock") { return .opened }
        return .unknown
    }

    private func glassPhase(_ v: Any?) -> GlassPhase {
        guard let s = (v as? String)?.lowercased() else {
            return bool(v) ? .opened : .unknown
        }
        if s.contains("clos") { return .closed }
        if s.contains("vent") || s.contains("tilt") { return .ventilating }
        if s.contains("mov") { return .moving }
        if s.contains("open") { return .opened }
        return .unknown
    }

    static func date(from v: Any) -> Date? {
        if let t = v as? TimeInterval {
            // 毫秒或秒
            return Date(timeIntervalSince1970: t > 1_600_000_000_000 ? t / 1000 : t)
        }
        if let s = v as? String {
            let fmts = ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd'T'HH:mm:ssZ",
                        "yyyy-MM-dd HH:mm", "yyyy-MM-dd"]
            let df = DateFormatter()
            df.locale = Locale(identifier: "en_US_POSIX")
            for f in fmts {
                df.dateFormat = f
                if let d = df.date(from: s) { return d }
            }
            if let t = Double(s) {
                return Date(timeIntervalSince1970: t > 1_600_000_000_000 ? t / 1000 : t)
            }
        }
        return nil
    }
}
