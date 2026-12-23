import SwiftUI

/// 24-hour circular dial canvas with outer hour bezel, colored task arcs, center schedule pills, and live hand.
struct TodayDayRingDial: View {
    let weekdayLabel: String
    let segments: [TodayDayRingSegment]
    let selectedTaskID: UUID?
    let nowFraction: Double?
    let use24Hour: Bool
    let onSelectTask: (NebliiTask) -> Void
    let onToggleComplete: (NebliiTask) -> Void
    let onQuickAdd: () -> Void

    var body: some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height)
            let center = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let outerRadius = size * 0.48
            let bezelWidth = size * 0.11
            let arcRadius = outerRadius - bezelWidth * 0.88
            let arcStroke = size * 0.082
            let innerDiameter = (arcRadius - arcStroke * 0.62) * 2

            ZStack {
                dialBezel(size: size, center: center, outerRadius: outerRadius, bezelWidth: bezelWidth)
                taskArcs(arcRadius: arcRadius, arcStroke: arcStroke, center: center)
                if let nowFraction {
                    nowIndicator(
                        fraction: nowFraction,
                        center: center,
                        innerRadius: arcRadius - arcStroke * 0.45,
                        outerRadius: outerRadius - 3
                    )
                }
                centerScheduleHub(diameter: innerDiameter)
            }
        }
    }

    private func dialBezel(
        size: CGFloat,
        center: CGPoint,
        outerRadius: CGFloat,
        bezelWidth: CGFloat
    ) -> some View {
        let bezelMidRadius = outerRadius - bezelWidth / 2
        let majorHours = [0, 3, 6, 9, 12, 15, 18, 21]

        return ZStack {
            Circle()
                .stroke(NebliiColor.oledSurface, lineWidth: bezelWidth)
                .frame(width: bezelMidRadius * 2, height: bezelMidRadius * 2)

            Circle()
                .stroke(NebliiColor.divider.opacity(0.9), lineWidth: 1)
                .frame(width: outerRadius * 2, height: outerRadius * 2)

            ForEach(0..<24, id: \.self) { hour in
                let isMajor = hour % 3 == 0
                let angle = TodayDayRingGeometry.angleRadians(forFraction: Double(hour) / 24.0)
                let tickOuter = outerRadius - 4
                let tickInner = tickOuter - (isMajor ? 7 : 4)
                Path { path in
                    path.move(to: point(center: center, radius: tickInner, angle: angle))
                    path.addLine(to: point(center: center, radius: tickOuter, angle: angle))
                }
                .stroke(
                    isMajor ? NebliiColor.secondaryInk.opacity(0.75) : NebliiColor.tertiaryInk.opacity(0.45),
                    style: StrokeStyle(lineWidth: isMajor ? 1.4 : 1, lineCap: .round)
                )
            }

            ForEach(majorHours, id: \.self) { hour in
                let angle = TodayDayRingGeometry.angleRadians(forFraction: Double(hour) / 24.0)
                let labelRadius = bezelMidRadius - 1
                let pos = point(center: center, radius: labelRadius, angle: angle)
                Text(String(format: "%02d", hour))
                    .font(.system(size: max(10, size * 0.032), weight: .semibold).monospacedDigit())
                    .foregroundStyle(NebliiColor.secondaryInk)
                    .position(pos)
            }
        }
    }

    private func taskArcs(arcRadius: CGFloat, arcStroke: CGFloat, center: CGPoint) -> some View {
        ZStack {
            Circle()
                .stroke(NebliiColor.oledElevated.opacity(0.55), lineWidth: arcStroke)
                .frame(width: arcRadius * 2, height: arcRadius * 2)

            ForEach(segments) { segment in
                let isSelected = selectedTaskID == segment.id
                let color = segment.task.badgeColor.fillColor
                let opacity = segment.task.isCompleted ? 0.42 : (isSelected ? 1.0 : 0.92)

                Circle()
                    .trim(from: segment.startFraction, to: segment.endFraction)
                    .stroke(
                        color.opacity(opacity),
                        style: StrokeStyle(
                            lineWidth: isSelected ? arcStroke + 3 : arcStroke,
                            lineCap: .round
                        )
                    )
                    .frame(width: arcRadius * 2, height: arcRadius * 2)
                    .rotationEffect(.degrees(-90))
                    .onTapGesture { onSelectTask(segment.task) }

                if segment.durationMinutes >= 40 {
                    let midAngle = TodayDayRingGeometry.angleRadians(forFraction: segment.midFraction)
                    let labelPos = point(center: center, radius: arcRadius, angle: midAngle)
                    let deg = (segment.midFraction * 360.0)
                    let uprightAngle: Double = (deg > 90 && deg < 270) ? (deg - 180) : deg

                    HStack(spacing: 3) {
                        Text(segment.task.emoji).font(.system(size: 10))
                        if segment.durationMinutes >= 75 {
                            Text(segment.task.title)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(NebliiColor.cosmicLatteInk)
                                .lineLimit(1)
                                .frame(maxWidth: 56)
                        }
                    }
                    .rotationEffect(.degrees(uprightAngle))
                    .position(labelPos)
                    .allowsHitTesting(false)
                }
            }
        }
    }

    private func nowIndicator(
        fraction: Double,
        center: CGPoint,
        innerRadius: CGFloat,
        outerRadius: CGFloat
    ) -> some View {
        let angle = TodayDayRingGeometry.angleRadians(forFraction: fraction)
        let start = point(center: center, radius: innerRadius, angle: angle)
        let end = point(center: center, radius: outerRadius, angle: angle)
        return ZStack {
            Path { path in
                path.move(to: start)
                path.addLine(to: end)
            }
            .stroke(NebliiColor.cosmicLatte, style: StrokeStyle(lineWidth: 2, lineCap: .round))

            Circle()
                .fill(NebliiColor.cosmicLatte)
                .frame(width: 9, height: 9)
                .position(end)
        }
        .allowsHitTesting(false)
    }

    private func centerScheduleHub(diameter: CGFloat) -> some View {
        let displayed = Array(segments.prefix(4))
        return VStack(spacing: 6) {
            Text(weekdayLabel)
                .font(.system(size: 11, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(NebliiColor.cosmicLatte)
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(NebliiColor.oledElevated, in: Capsule())

            if displayed.isEmpty {
                VStack(spacing: 6) {
                    Text("No timed blocks")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(NebliiColor.secondaryInk)
                    Button(action: onQuickAdd) {
                        Label("Add block", systemImage: "plus")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(NebliiColor.cosmicLatteInk)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(NebliiColor.cosmicLatte, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.top, 4)
            } else {
                VStack(spacing: 4) {
                    ForEach(displayed) { segment in
                        centerRowPill(for: segment)
                    }
                    if segments.count > 4 {
                        Text("+\(segments.count - 4) more")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(NebliiColor.tertiaryInk)
                    }
                }
            }
        }
        .frame(width: diameter * 0.84)
    }

    private func centerRowPill(for segment: TodayDayRingSegment) -> some View {
        let task = segment.task
        let isSelected = selectedTaskID == task.id
        let range = TodayDayRingGeometry.formattedRange(
            startMinutes: segment.startMinutes,
            durationMinutes: task.durationMinutes,
            use24Hour: use24Hour
        )
        return HStack(spacing: 5) {
            Button { onToggleComplete(task) } label: {
                Text(task.emoji).font(.system(size: 11))
            }
            .buttonStyle(.plain)

            Text(task.title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(task.isCompleted ? NebliiColor.tertiaryInk : NebliiColor.primaryInk)
                .strikethrough(task.isCompleted)
                .lineLimit(1)

            Spacer(minLength: 2)

            Text(range)
                .font(.system(size: 9, weight: .medium).monospacedDigit())
                .foregroundStyle(NebliiColor.secondaryInk)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            task.badgeColor.fillColor.opacity(isSelected ? 0.24 : 0.13),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(
                    task.badgeColor.fillColor.opacity(isSelected ? 0.8 : 0.35),
                    lineWidth: isSelected ? 1.2 : 0.6
                )
        )
        .onTapGesture { onSelectTask(task) }
    }

    private func point(center: CGPoint, radius: CGFloat, angle: Double) -> CGPoint {
        CGPoint(
            x: center.x + CGFloat(cos(angle)) * radius,
            y: center.y + CGFloat(sin(angle)) * radius
        )
    }
}
