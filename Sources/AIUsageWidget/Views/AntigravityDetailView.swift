import SwiftUI

struct AntigravityStatusCard: View {
    let antigravity: AntigravityUsageData

    var body: some View {
        BrandedGraphiteCard(
            brandGradient: MacTheme.antigravityGradient,
            cornerRadius: 14
        ) {
            VStack(alignment: .leading, spacing: 12) {
                // Card Header
                HStack {
                    HStack(spacing: 7) {
                        if let image = BrandAssets.shared.antigravityIcon14 {
                            Image(nsImage: image)
                        } else {
                            Image(systemName: "sparkles")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(MacTheme.antigravityGradient)
                        }
                        Text("Google Antigravity")
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundColor(MacTheme.textPrimary)
                    }

                    Spacer()

                    Text(badgeText)
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(MacTheme.antigravityPrimary.opacity(0.18))
                        .foregroundColor(antigravity.hasLiveStatus ? MacTheme.antigravityPrimary : MacTheme.textSecondary)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .strokeBorder(MacTheme.antigravityPrimary.opacity(0.3), lineWidth: 0.5)
                        )
                }

                Text(subtitle)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(MacTheme.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                if antigravity.nativeQuotaWindows.isEmpty {
                    HStack {
                        Text("Live quotas").font(.system(size: 11, weight: .semibold))
                        Spacer()
                        Text("Unavailable")
                            .font(.system(size: 10))
                            .foregroundColor(MacTheme.textSecondary)
                    }
                } else {
                    ForEach(Array(antigravity.nativeQuotaWindows.enumerated()), id: \.element.id) { index, window in
                        if index > 0 { GraphiteDivider() }
                        quotaRow(label(for: window), usedPercent: window.usedPercent, reset: window.resetText)
                    }
                }

                if !antigravity.liveError.isEmpty {
                    Text(antigravity.liveError)
                        .font(.system(size: 10))
                        .foregroundColor(MacTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let fetchedAt = antigravity.quotaFetchedAt {
                    Text("Updated \(fetchedAt, style: .time)")
                        .font(.system(size: 9))
                        .foregroundColor(MacTheme.textTertiary)
                }
            }
        }
    }

    private var badgeText: String {
        guard antigravity.hasLiveStatus else { return "Offline" }
        return antigravity.liveSource.isEmpty ? "Antigravity" : antigravity.liveSource
    }

    private var subtitle: String {
        let parts = ["Account-wide limits"] + [antigravity.accountPlan, antigravity.accountEmail].filter { !$0.isEmpty }
        return parts.joined(separator: " · ")
    }

    private func label(for window: AntigravityQuotaWindow) -> String {
        let base = window.cadence == .fiveHour ? "5-hour window" : "Current week"
        let families = Set(antigravity.nativeQuotaWindows.map(\.family))
        return families.count > 1 ? "\(base) (\(window.family))" : base
    }

    @ViewBuilder
    private func quotaRow(_ label: String, usedPercent: Double?, reset: String) -> some View {
        if let usedPercent {
            ProgressBarRow(
                label: label,
                valueText: String(format: "%.0f%%", usedPercent),
                progressPct: usedPercent,
                resetText: reset.isEmpty ? nil : reset,
                accentGradient: progressGradient(usedPct: usedPercent)
            )
        } else {
            HStack {
                Text(label).font(.system(size: 11, weight: .semibold))
                Spacer()
                Text("Unavailable")
                    .font(.system(size: 10))
                    .foregroundColor(MacTheme.textSecondary)
            }
        }
    }
}

struct AntigravityDetailView: View {
    @ObservedObject var manager: UsageManager

    var body: some View {
        ScrollView { content }
    }

    /// Tab content without the scroll container (also used to render previews).
    var content: some View {
            VStack(alignment: .leading, spacing: 14) {
                AntigravityStatusCard(antigravity: manager.antigravityData)

                if !manager.antigravityData.thirdPartyQuotaWindows.isEmpty {
                    AntigravityThirdPartyQuotaFooter(antigravity: manager.antigravityData)
                        .padding(.horizontal, 2)
                }

                Text("History below is from this Mac only. Account limits above include all devices using the same account.")
                    .font(.system(size: 10))
                    .foregroundColor(MacTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("Last \(manager.antigravityData.historyDays) days · reconstructed from local sessions")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(MacTheme.textSecondary)

                HStack(spacing: 10) {
                    DetailCard(
                        title: manager.antigravityData.historyIsPartial ? "Tracked Tokens* (30 days)" : "Tokens (30 days)",
                        value: UsageManager.formatTokens(manager.antigravityData.totalTokens),
                        icon: "bolt.ring.closed",
                        accentGradient: MacTheme.antigravityGradient,
                        primaryColor: MacTheme.antigravityPrimary
                    )
                    DetailCard(
                        title: "Sessions (30 days)",
                        value: "\(manager.antigravityData.totalSessions)",
                        icon: "square.stack.3d.up.fill",
                        accentGradient: MacTheme.antigravityGradient,
                        primaryColor: MacTheme.antigravityPrimary
                    )
                }

                if !manager.antigravityData.historyDiagnostic.isEmpty {
                    Label(manager.antigravityData.historyDiagnostic, systemImage: manager.antigravityData.historyIsPartial ? "exclamationmark.triangle" : "info.circle")
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundColor(manager.antigravityData.historyIsPartial ? MacTheme.warning : MacTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                sectionTitle("ANTIGRAVITY MODELS")
                VStack(spacing: 6) {
                    ForEach(manager.antigravityData.modelUsage) { model in
                        GlassCard(cornerRadius: 10, padding: 8) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(model.modelName)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(MacTheme.textPrimary)
                                        .lineLimit(1)
                                    Spacer()
                                    Text(UsageManager.formatTokens(model.totalTokens))
                                        .font(.system(size: 11, weight: .bold, design: .monospaced))
                                        .foregroundColor(MacTheme.antigravityPrimary)
                                }
                                HStack(spacing: 6) {
                                    LabelBadge(label: "In", val: UsageManager.formatTokens(model.inputTokens))
                                    LabelBadge(label: "Out", val: UsageManager.formatTokens(model.outputTokens))
                                    LabelBadge(label: "Cache", val: UsageManager.formatTokens(model.cacheReadTokens))
                                }
                            }
                        }
                    }
                }

                sectionTitle("RECENT DAILY ACTIVITY")
                VStack(spacing: 6) {
                    ForEach(manager.antigravityData.dailyUsage.prefix(10)) { item in
                        GlassCard(cornerRadius: 10, padding: 8) {
                            HStack {
                                Text(item.date)
                                    .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                Spacer()
                                Text("\(item.sessionCount) session\(item.sessionCount == 1 ? "" : "s")")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundColor(MacTheme.textSecondary)
                                Text(UsageManager.formatTokens(item.tokensUsed))
                                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                                    .foregroundColor(MacTheme.antigravityPrimary)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundColor(MacTheme.textSecondary)
            .tracking(0.5)
    }
}

/// Antigravity's separate allowance for Claude and GPT models used inside Antigravity.
/// Unrelated to the Claude Code and Codex subscriptions.
struct AntigravityThirdPartyQuotaFooter: View {
    let antigravity: AntigravityUsageData

    private var windows: [AntigravityQuotaWindow] { antigravity.thirdPartyQuotaWindows }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Claude/GPT models via Antigravity")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(MacTheme.textPrimary)

            if windows.contains(where: { ($0.usedPercent ?? 0) > 0 }) {
                ForEach(windows) { window in
                    if let used = window.usedPercent {
                        ProgressBarRow(
                            label: label(for: window),
                            valueText: String(format: "%.0f%% used", used),
                            progressPct: used,
                            resetText: window.resetText.isEmpty ? nil : window.resetText,
                            accentGradient: progressGradient(usedPct: used)
                        )
                    }
                }
            } else {
                Text(summary)
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .foregroundColor(MacTheme.textSecondary)
            }

            if !antigravity.hasLiveStatus && !antigravity.liveError.isEmpty {
                Text(antigravity.liveError)
                    .font(.system(size: 9))
                    .foregroundColor(MacTheme.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func label(for window: AntigravityQuotaWindow) -> String {
        window.cadence == .fiveHour ? "5-hour limit" : "Weekly limit"
    }

    private var summary: String {
        windows.map { window in
            let used = window.usedPercent.map { String(format: "%.0f%% used", $0) } ?? "unavailable"
            return "\(label(for: window)): \(used)"
        }
        .joined(separator: " · ")
    }
}
