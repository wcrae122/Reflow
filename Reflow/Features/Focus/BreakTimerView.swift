import SwiftUI

/// 短休息／長休息的全螢幕計時。背景用淡綠色和專注狀態一眼分開；
/// 時間以時間戳計算，切到背景或鎖屏再回來仍然準確。
struct BreakTimerView: View {
    let kind: TimerMode
    let minutes: Int

    @Environment(\.dismiss) private var dismiss
    @State private var startedAt = Date()
    @State private var showSkipConfirmation = false

    private var totalSeconds: TimeInterval {
        TimeInterval(minutes * 60)
    }

    private var title: LocalizedStringKey {
        kind == .longBreak ? "長休息" : "短休息"
    }

    private var subtitle: LocalizedStringKey {
        kind == .longBreak ? "好好充電，再回來。" : "離開螢幕，讓注意力沉澱一下。"
    }

    var body: some View {
        ZStack {
            Palette.breakCanvas.ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    HStack(spacing: 6) {
                        Image(systemName: kind.icon)
                            .font(.system(size: 13, weight: .bold))
                        Text(title)
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundStyle(Palette.mint)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Capsule().fill(Palette.mintSoft))

                    Spacer()

                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundStyle(Palette.textSecondary)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Palette.surface.opacity(0.7)))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text("關閉"))
                }
                .padding(.horizontal, 22)
                .padding(.top, 10)

                Spacer()

                TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
                    let elapsed = timeline.date.timeIntervalSince(startedAt)
                    let remaining = max(0, totalSeconds - elapsed)
                    let progress = min(1, max(0, elapsed / totalSeconds))
                    let finished = remaining <= 0

                    VStack(spacing: 20) {
                        Text(finished ? "休息結束" : subtitle)
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(Palette.textSecondary)
                            .multilineTextAlignment(.center)

                        Text(verbatim: finished ? "00:00" : ContentView.clock(remaining))
                            .font(ReflowType.timer)
                            .foregroundStyle(finished ? Palette.mint : Palette.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.55)
                            .contentTransition(.numericText())

                        VStack(spacing: 8) {
                            GeometryReader { geometry in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Palette.stroke)
                                    Capsule()
                                        .fill(Palette.mint)
                                        .frame(width: max(8, geometry.size.width * progress))
                                        .animation(.linear(duration: 0.4), value: progress)
                                }
                            }
                            .frame(height: 8)
                            .padding(.horizontal, 18)

                            Text(finished ? "準備好了就回到專注。" : "\(minutes) 分鐘 · 時間到會用通知提醒你")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Palette.textTertiary)
                                .monospacedDigit()
                        }

                        if finished {
                            Label("休息是專注的一部分", systemImage: "leaf.fill")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundStyle(Palette.mint)
                                .padding(.top, 4)
                        }
                    }
                    .padding(.horizontal, 22)
                }

                Spacer()

                VStack(spacing: 10) {
                    TimelineView(.periodic(from: .now, by: 0.5)) { timeline in
                        let finished = timeline.date.timeIntervalSince(startedAt) >= totalSeconds
                        Button {
                            if finished {
                                dismiss()
                            } else {
                                showSkipConfirmation = true
                            }
                        } label: {
                            Label(finished ? "回到專注" : "跳過休息", systemImage: finished ? "arrow.clockwise" : "forward.end.fill")
                        }
                        .buttonStyle(PrimaryButtonStyle(tint: Palette.mint))
                    }

                    if kind == .shortBreak {
                        Text("短休息預設 \(minutes) 分鐘；長休息可在設定裡調整。")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(Palette.textTertiary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            startedAt = Date()
            if !ProcessInfo.processInfo.arguments.contains("-noNotify") {
                FocusNotifications.scheduleBreak(minutes: minutes)
            }
        }
        .onDisappear {
            FocusNotifications.cancelBreak()
        }
        .confirmationDialog(
            "要跳過這次休息嗎？",
            isPresented: $showSkipConfirmation,
            titleVisibility: .visible
        ) {
            Button("跳過休息") { dismiss() }
            Button("繼續休息", role: .cancel) {}
        } message: {
            Text("休息不計點，但能讓下一段專注更穩。")
        }
    }

    private enum ContentView {
        static func clock(_ seconds: TimeInterval) -> String {
            let total = max(0, Int(seconds.rounded(.up)))
            return String(format: "%02d:%02d", total / 60, total % 60)
        }
    }
}
