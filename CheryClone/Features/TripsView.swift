//
//  TripsView.swift
//  CheryClone
//
//  行程。对应 cherycar 的 TripsView：
//  「这天没有行程记录」「这段行程没有轨迹点」，日期格式 yyyy-MM-dd HH:mm:ss。
//

import SwiftUI

struct TripsView: View {

    @EnvironmentObject var store: AppStore
    @EnvironmentObject var settings: AppSettings

    @State private var expandedTrip: String?

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: Theme.vSpacing) {
                header

                if store.tripsLoading && store.trips.isEmpty {
                    loadingBlock
                } else if store.trips.isEmpty {
                    emptyBlock
                } else {
                    ForEach(groupedTrips, id: \.day) { group in
                        daySection(group)
                    }
                }

                Spacer().frame(height: 76)
            }
            .padding(.horizontal, Theme.hPadding)
            .padding(.top, 8)
        }
        .background(Theme.pageBG.ignoresSafeArea())
        .refreshable { await store.loadTrips() }
        .onAppear {
            if store.trips.isEmpty {
                Task { await store.loadTrips() }
            }
        }
    }

    // MARK: - 顶部

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("行程记录")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text(summaryText)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            }
            Spacer()
            if store.tripsLoading {
                ProgressView().scaleEffect(0.8)
            }
        }
    }

    private var summaryText: String {
        guard !store.trips.isEmpty else { return "近 30 天" }
        let km = store.trips.reduce(0) { $0 + $1.mileageKm }
        return String(format: "近 30 天 · %d 段 · %.1f km", store.trips.count, km)
    }

    // MARK: - 状态块

    private var loadingBlock: some View {
        PanelCard {
            VStack(spacing: 10) {
                ProgressView()
                Text("行程加载中…")
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
        }
    }

    private var emptyBlock: some View {
        PanelCard {
            VStack(spacing: 10) {
                EmptyHint(symbol: "clock.arrow.circlepath",
                          title: store.tripsError ?? "这天没有行程记录",
                          subtitle: store.tripsError == nil ? "有行程后会自动出现在这里" : nil)
                if store.tripsError != nil {
                    Button {
                        Task { await store.loadTrips() }
                    } label: {
                        Text("重试")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 8)
                            .background(Capsule().fill(Theme.accentSoft))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - 分组

    private struct DayGroup {
        let day: Date
        let trips: [Trip]
    }

    private var groupedTrips: [DayGroup] {
        let cal = Calendar.current
        let dict = Dictionary(grouping: store.trips) { trip -> Date in
            cal.startOfDay(for: trip.startTime)
        }
        return dict.map { DayGroup(day: $0.key, trips: $0.value.sorted { $0.startTime > $1.startTime }) }
            .sorted { $0.day > $1.day }
    }

    private func daySection(_ group: DayGroup) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text(dayText(group.day))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.textSecondary)
                Text("\(group.trips.count) 段")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
                Spacer()
                Text(String(format: "%.1f km", group.trips.reduce(0) { $0 + $1.mileageKm }))
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(Theme.textTertiary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 4)

            ForEach(group.trips) { trip in
                tripRow(trip)
            }
        }
    }

    private func dayText(_ d: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(d) { return "今天" }
        if cal.isDateInYesterday(d) { return "昨天" }
        let f = DateFormatter()
        f.dateFormat = "M月d日"
        return f.string(from: d)
    }

    // MARK: - 单条行程

    private func tripRow(_ trip: Trip) -> some View {
        let isExpanded = expandedTrip == trip.id
        return PanelCard(padding: 14) {
            VStack(spacing: 10) {
                Button {
                    withAnimation(.easeInOut(duration: 0.22)) {
                        expandedTrip = isExpanded ? nil : trip.id
                    }
                } label: {
                    VStack(spacing: 9) {
                        HStack {
                            Text(timeRange(trip))
                                .font(.system(size: 13, weight: .medium, design: .monospaced))
                                .foregroundStyle(Theme.textPrimary)
                            Spacer()
                            Text(String(format: "%.1f km", trip.mileageKm))
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(Theme.accent)
                                .monospacedDigit()
                            Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(Theme.textTertiary)
                        }

                        HStack(spacing: 16) {
                            miniMetric("时长", value: durationText(trip))
                            miniMetric("均速", value: String(format: "%.0f km/h", trip.avgSpeed))
                            miniMetric("最高", value: String(format: "%.0f km/h", trip.maxSpeed))
                            Spacer()
                        }
                    }
                }
                .buttonStyle(.plain)

                if isExpanded {
                    Divider()
                    VStack(spacing: 8) {
                        HStack(spacing: 14) {
                            expandMetric("油耗", String(format: "%.2f L", trip.fuelL))
                            expandMetric("电耗", String(format: "%.2f kWh", trip.elecKwh))
                            expandMetric("轨迹点", "\(trip.points.count)")
                        }
                        if trip.points.isEmpty {
                            Text("这段行程没有轨迹点")
                                .font(.system(size: 11))
                                .foregroundStyle(Theme.textTertiary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                        } else {
                            TripTraceView(points: trip.points)
                                .frame(height: 88)
                        }
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            }
        }
    }

    private func timeRange(_ t: Trip) -> String {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return "\(f.string(from: t.startTime)) – \(f.string(from: t.endTime))"
    }

    private func durationText(_ t: Trip) -> String {
        let m = Int(t.duration / 60)
        if m >= 60 { return String(format: "%dh%02dm", m / 60, m % 60) }
        return "\(m) min"
    }

    private func miniMetric(_ title: String, value: String) -> some View {
        HStack(spacing: 3) {
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(Theme.textTertiary)
            Text(value)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.textSecondary)
                .monospacedDigit()
        }
    }

    private func expandMetric(_ title: String, _ value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 13, weight: .medium, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
                .monospacedDigit()
            Text(title)
                .font(.system(size: 10))
                .foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - 轨迹缩略图

/// 用 Canvas 画轨迹。Canvas 是 iOS 15+，16.3 可用。
struct TripTraceView: View {
    let points: [TripPoint]

    var body: some View {
        GeometryReader { geo in
            let normalized = normalize(points, in: geo.size)
            Canvas { ctx, size in
                guard normalized.count > 1 else { return }
                var path = Path()
                path.move(to: normalized[0])
                for p in normalized.dropFirst() {
                    path.addLine(to: p)
                }
                ctx.stroke(path, with: .color(Theme.accent),
                           style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))

                // 起点
                if let first = normalized.first {
                    ctx.fill(Path(ellipseIn: CGRect(x: first.x - 3.5, y: first.y - 3.5, width: 7, height: 7)),
                             with: .color(Theme.success))
                }
                // 终点
                if let last = normalized.last {
                    ctx.fill(Path(ellipseIn: CGRect(x: last.x - 4.5, y: last.y - 4.5, width: 9, height: 9)),
                             with: .color(Theme.danger))
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.groupedBG)
            )
        }
    }

    private func normalize(_ pts: [TripPoint], in size: CGSize) -> [CGPoint] {
        guard !pts.isEmpty else { return [] }
        let lats = pts.map(\.lat), lons = pts.map(\.lon)
        guard let minLat = lats.min(), let maxLat = lats.max(),
              let minLon = lons.min(), let maxLon = lons.max() else { return [] }

        let pad: CGFloat = 12
        let w = max(1, size.width - pad * 2)
        let h = max(1, size.height - pad * 2)
        let latSpan = max(0.0001, maxLat - minLat)
        let lonSpan = max(0.0001, maxLon - minLon)
        // 保持比例：取较大跨度作为基准
        let scale = min(w / CGFloat(lonSpan), h / CGFloat(latSpan))

        return pts.map { p in
            let x = pad + CGFloat(p.lon - minLon) * scale + (w - CGFloat(lonSpan) * scale) / 2
            let y = pad + CGFloat(maxLat - p.lat) * scale + (h - CGFloat(latSpan) * scale) / 2
            return CGPoint(x: x, y: y)
        }
    }
}
