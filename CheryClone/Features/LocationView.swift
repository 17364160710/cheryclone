//
//  LocationView.swift
//  CheryClone
//
//  地图与寻车。对应 cherycar 的 LocationView / LiveCarMap / RoutePlanner / OneShotLocation。
//  地图 API 使用 iOS 16.3 仍可用的旧接口 Map(coordinateRegion:annotationItems:)，
//  不使用 iOS 17 的 Map(position:) 与 MapCameraPosition。
//  导航 URL scheme 取自 cherycar 的 __cstring 原文。
//

import SwiftUI
import MapKit
import CoreLocation

struct LocationView: View {

    @EnvironmentObject var store: AppStore
    @EnvironmentObject var settings: AppSettings

    @StateObject private var locator = LocationProvider()
    @State private var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 30.5928, longitude: 114.3055),
        span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02)
    )
    @State private var showNavSheet = false
    @State private var hasCentered = false

    var body: some View {
        ZStack(alignment: .top) {
            mapLayer

            VStack(spacing: 10) {
                topBar

                if !hasVehicleLocation {
                    noLocationHint
                }

                Spacer()

                bottomPanel
            }
            .padding(.horizontal, Theme.hPadding)
            .padding(.top, 8)
            .padding(.bottom, 78)
        }
        .background(Theme.pageBG.ignoresSafeArea())
        .onAppear {
            locator.requestPermission()
            syncRegion()
        }
        .onChange(of: store.vehicle.latitude) { _ in
            syncRegion()
        }
        .confirmationDialog("选择导航应用", isPresented: $showNavSheet, titleVisibility: .visible) {
            ForEach(navApps, id: \.name) { app in
                Button(app.name) { openNav(app) }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("未检测到已安装的导航应用时，将回退到系统地图")
        }
    }

    // MARK: - 地图

    private var mapLayer: some View {
        Map(
            coordinateRegion: $region,
            showsUserLocation: true,
            annotationItems: annotations
        ) { item in
            MapAnnotation(coordinate: item.coordinate) {
                carPin
            }
        }
        .ignoresSafeArea()
    }

    private var carPin: some View {
        VStack(spacing: 2) {
            ZStack {
                Circle()
                    .fill(Theme.accent)
                    .frame(width: 34, height: 34)
                    .shadow(color: Theme.accent.opacity(0.35), radius: 8, y: 3)
                Image(systemName: "car.fill")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
            }
            Text(settings.displayPlate(real: store.credentials.plate))
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(Theme.textPrimary)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(Capsule().fill(.white.opacity(0.9)))
        }
    }

    private var hasVehicleLocation: Bool {
        store.vehicle.latitude != 0 && store.vehicle.longitude != 0
    }

    private var annotations: [CarAnnotation] {
        guard hasVehicleLocation else { return [] }
        return [CarAnnotation(
            id: "car",
            coordinate: CLLocationCoordinate2D(latitude: store.vehicle.latitude,
                                               longitude: store.vehicle.longitude)
        )]
    }

    // MARK: - 顶部

    private var topBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "location.fill")
                .font(.system(size: 13))
                .foregroundStyle(Theme.accent)
            Text(distanceText)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
            Spacer()
            if store.isRefreshing {
                ProgressView().scaleEffect(0.7)
            }
            Button {
                syncRegion(force: true)
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            } label: {
                Image(systemName: "scope")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Theme.accentSoft))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(.regularMaterial)
        )
    }

    private var noLocationHint: some View {
        HStack(spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(Theme.warning)
            Text("车辆上报位置后，这里会显示地图定位")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .fill(.regularMaterial)
        )
    }

    // MARK: - 底部面板

    private var bottomPanel: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                locationMetric("距我", value: distanceShort, unit: "")
                Rectangle().fill(Theme.separator).frame(width: 0.5, height: 26)
                locationMetric("方向", value: headingText, unit: "")
                Rectangle().fill(Theme.separator).frame(width: 0.5, height: 26)
                locationMetric("状态", value: store.vehicle.online ? "在线" : "离线", unit: "")
            }

            HStack(spacing: 10) {
                Button {
                    UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                    Task { await store.request(.find) }
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "light.beacon.max.fill")
                            .font(.system(size: 14))
                        Text("闪灯鸣笛寻车")
                            .font(.system(size: 14, weight: .medium))
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Theme.accent)
                    )
                }
                .buttonStyle(.plain)

                Button {
                    showNavSheet = true
                } label: {
                    Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Theme.accent)
                        .frame(width: 46, height: 46)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Theme.accentSoft)
                        )
                }
                .buttonStyle(.plain)
                .disabled(!hasVehicleLocation)
                .opacity(hasVehicleLocation ? 1 : 0.4)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                .fill(.regularMaterial)
        )
    }

    private func locationMetric(_ title: String, value: String, unit: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 15, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - 距离

    private var distanceMeters: Double? {
        guard hasVehicleLocation, let user = locator.location else { return nil }
        let a = CLLocation(latitude: user.coordinate.latitude, longitude: user.coordinate.longitude)
        let b = CLLocation(latitude: store.vehicle.latitude, longitude: store.vehicle.longitude)
        return a.distance(from: b)
    }

    private var distanceText: String {
        guard let d = distanceMeters else { return "暂无定位数据" }
        if d < 1000 { return String(format: "距我 %.0f 米", d) }
        return String(format: "距我 %.2f 公里", d / 1000)
    }

    private var distanceShort: String {
        guard let d = distanceMeters else { return "—" }
        if d < 1000 { return String(format: "%.0fm", d) }
        return String(format: "%.1fkm", d / 1000)
    }

    private var headingText: String {
        let h = store.vehicle.headingDegrees
        guard h != 0 else { return "—" }
        let dirs = ["北", "东北", "东", "东南", "南", "西南", "西", "西北"]
        let idx = Int((h + 22.5) / 45) % 8
        return dirs[idx]
    }

    // MARK: - 区域同步

    private func syncRegion(force: Bool = false) {
        guard hasVehicleLocation else { return }
        if hasCentered && !force { return }
        hasCentered = true
        withAnimation(.easeInOut(duration: 0.4)) {
            region = MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: store.vehicle.latitude,
                                               longitude: store.vehicle.longitude),
                span: MKCoordinateSpan(latitudeDelta: 0.008, longitudeDelta: 0.008)
            )
        }
    }

    // MARK: - 导航

    struct NavApp: Identifiable {
        let name: String
        let urlTemplate: String
        var id: String { name }
    }

    /// URL 模板取自 cherycar 的 __cstring 原文
    private var navApps: [NavApp] {
        let lat = store.vehicle.latitude
        let lon = store.vehicle.longitude
        let name = settings.displayCarName(real: store.credentials.carName)
        let escaped = name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? ""
        return [
            NavApp(name: "高德地图",
                   urlTemplate: "iosamap://path?sourceApplication=RuiYunZhiXing&dlat=\(lat)&dlon=\(lon)&dname=\(escaped)&dev=0&t=0"),
            NavApp(name: "百度地图",
                   urlTemplate: "baidumap://map/direction?destination=latlng:\(lat),\(lon)|name:\(escaped)&coord_type=gcj02&mode=driving&src=RuiYunZhiXing"),
            NavApp(name: "腾讯地图",
                   urlTemplate: "qqmap://map/routeplan?type=drive&tocoord=\(lat),\(lon)&to=\(escaped)&referer=RuiYunZhiXing"),
            NavApp(name: "系统地图",
                   urlTemplate: "https://maps.apple.com/?daddr=\(lat),\(lon)"),
        ]
    }

    private func openNav(_ app: NavApp) {
        guard let url = URL(string: app.urlTemplate) else { return }
        UIApplication.shared.open(url, options: [:]) { ok in
            if !ok, let fallback = URL(string: "https://maps.apple.com/?daddr=\(store.vehicle.latitude),\(store.vehicle.longitude)") {
                UIApplication.shared.open(fallback)
            }
        }
    }
}

// MARK: - 标注模型

struct CarAnnotation: Identifiable {
    let id: String
    let coordinate: CLLocationCoordinate2D
}

// MARK: - 定位

final class LocationProvider: NSObject, ObservableObject, CLLocationManagerDelegate {

    @Published var location: CLLocation?
    @Published var authorized = false

    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        DispatchQueue.main.async {
            self.authorized = manager.authorizationStatus == .authorizedWhenInUse
                || manager.authorizationStatus == .authorizedAlways
        }
        if authorized { manager.startUpdatingLocation() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        DispatchQueue.main.async { self.location = last }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // 静默：无定位时界面显示「暂无定位数据」
    }
}
