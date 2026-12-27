import SwiftUI

/// Bottom sheet with a 2-wheel Hours/Minutes picker and warm-cream Start CTA for custom focus durations.
public struct FocusCustomDurationSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var selectedHours: Int
    @State private var selectedMinutes: Int
    private let onStart: (Int) -> Void

    public init(initialMinutes: Int, onStart: @escaping (Int) -> Void) {
        let clamped = min(max(initialMinutes, 5), 180)
        _selectedHours = State(initialValue: clamped / 60)
        _selectedMinutes = State(initialValue: ((clamped % 60) / 5) * 5)
        self.onStart = onStart
    }

    private var totalMinutes: Int {
        max(5, selectedHours * 60 + selectedMinutes)
    }

    public var body: some View {
        VStack(spacing: LiviiSpacing.lg) {
            HStack(spacing: 0) {
                Picker("Hours", selection: $selectedHours) {
                    ForEach(0...3, id: \.self) { hour in
                        Text(hour == 1 ? "1 hour" : "\(hour) hours")
                            .tag(hour)
                    }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
                .clipped()

                Picker("Minutes", selection: $selectedMinutes) {
                    ForEach(Array(stride(from: 0, through: 55, by: 5)), id: \.self) { minute in
                        Text("\(minute) min")
                            .tag(minute)
                    }
                }
                .pickerStyle(.wheel)
                .frame(maxWidth: .infinity)
                .clipped()
            }
            .frame(height: 190)
            .padding(.horizontal, LiviiSpacing.md)

            Button {
                onStart(totalMinutes)
                dismiss()
            } label: {
                HStack(spacing: 10) {
                    Text("Start")
                        .font(.system(size: 18, weight: .semibold))
                    Image(systemName: "play.fill")
                        .font(.system(size: 15, weight: .bold))
                }
                .foregroundStyle(LiviiColor.invertedInk)
                .frame(width: 170, height: 52)
                .background(LiviiColor.warmCream, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Start \(totalMinutes) minute focus session")
        }
        .padding(.top, LiviiSpacing.md)
        .padding(.bottom, LiviiSpacing.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LiviiColor.oledSurface.ignoresSafeArea())
    }
}

/// Bottom sheet configuring the end-of-focus alarm toggle.
public struct FocusAlarmSheet: View {
    @Binding var alarmEnabled: Bool

    public init(alarmEnabled: Binding<Bool>) {
        _alarmEnabled = alarmEnabled
    }

    public var body: some View {
        VStack(spacing: LiviiSpacing.md) {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LiviiColor.warmCream)
                .frame(width: 68, height: 68)
                .overlay {
                    Image(systemName: "alarm.waves.left.and.right")
                        .font(.system(size: 30, weight: .semibold))
                        .foregroundStyle(LiviiColor.invertedInk)
                }
                .shadow(color: LiviiColor.warmCream.opacity(0.35), radius: 14, x: 0, y: 0)
                .padding(.top, LiviiSpacing.sm)

            VStack(spacing: 8) {
                Text("Alert me when focus is ending")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(LiviiColor.primaryInk)
                    .multilineTextAlignment(.center)

                Text("A loud alarm rings when your focus ends — helpful when you lose track of time.")
                    .font(.system(size: 15))
                    .foregroundStyle(LiviiColor.secondaryInk)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, LiviiSpacing.md)
            }

            Divider()
                .overlay(LiviiColor.divider)
                .padding(.horizontal, LiviiSpacing.md)

            HStack(spacing: LiviiSpacing.sm) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Alarm")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(LiviiColor.primaryInk)
                    Text("Keeps ringing until you respond")
                        .font(.system(size: 14))
                        .foregroundStyle(LiviiColor.secondaryInk)
                }
                Spacer()
                Toggle("", isOn: $alarmEnabled)
                    .labelsHidden()
                    .tint(LiviiColor.warmCream)
            }
            .padding(.horizontal, LiviiSpacing.lg)

            Spacer(minLength: 0)
        }
        .padding(.top, LiviiSpacing.md)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LiviiColor.oledSurface.ignoresSafeArea())
    }
}
