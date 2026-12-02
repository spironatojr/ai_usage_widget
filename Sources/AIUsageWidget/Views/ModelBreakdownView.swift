import SwiftUI

struct CombinedModelItem: Identifiable {
    var id: String { "\(agent):\(modelID)" }
    let modelID: String
    let modelName: String
    let agent: String
    let tokens: Int64
    let gradient: LinearGradient
    let primaryColor: Color
}

struct ModelBreakdownView: View {
    @ObservedObject var manager: UsageManager
    
    var combinedModels: [CombinedModelItem] {
        var items: [CombinedModelItem] = []
        
        for m in manager.codexData.modelBreakdown {
            items.append(CombinedModelItem(
                modelID: m.modelName,
                modelName: m.modelName,
                agent: "Codex",
                tokens: m.totalTokens,
                gradient: MacTheme.codexGradient,
                primaryColor: MacTheme.codexPrimary
            ))
        }
        
        for m in manager.claudeData.modelUsage {
            items.append(CombinedModelItem(
                modelID: m.modelName,
                modelName: m.modelName,
                agent: "Claude",
                tokens: m.totalTokens,
                gradient: MacTheme.claudeGradient,
                primaryColor: MacTheme.claudePrimary
            ))
        }

        for m in manager.antigravityData.modelUsage {
            items.append(CombinedModelItem(
                modelID: m.modelName,
                modelName: m.modelName,
                agent: "Antigravity",
                tokens: m.totalTokens,
                gradient: MacTheme.antigravityGradient,
                primaryColor: MacTheme.antigravityPrimary
            ))
        }
        
        return items.sorted { $0.tokens > $1.tokens }
    }
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("ALL MODELS BREAKDOWN")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .foregroundColor(MacTheme.textSecondary)
                        .tracking(0.5)
                    
                    Spacer()
                    
                    Text("\(combinedModels.count) Models Tracked")
                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                        .foregroundColor(MacTheme.textSecondary)
                }
                .padding(.horizontal, 2)
                
                Text("Model totals from this Mac only · Claude & Codex: last 30 days")
                    .font(.system(size: 10))
                    .foregroundColor(MacTheme.textSecondary)

                if !manager.antigravityData.thirdPartyQuotaWindows.isEmpty {
                    AntigravityThirdPartyQuotaCard(antigravity: manager.antigravityData)
                }

                let grandTotal = max(combinedModels.map { $0.tokens }.reduce(0, +), 1)
                
                VStack(spacing: 8) {
                    ForEach(Array(combinedModels.enumerated()), id: \.element.id) { index, item in
                        let percentage = Double(item.tokens) / Double(grandTotal) * 100.0
                        
                        GlassCard(cornerRadius: 12, padding: 10) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack(spacing: 8) {
                                    // Rank Badge
                                    Text("#\(index + 1)")
                                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                                        .foregroundColor(MacTheme.textSecondary)
                                        .frame(width: 24, alignment: .leading)
                                    
                                    Text(item.modelName)
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(MacTheme.textPrimary)
                                    
                                    Spacer()
                                    
                                    // Agent Badge
                                    Text(item.agent)
                                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(item.primaryColor.opacity(0.18))
                                        .foregroundColor(item.primaryColor)
                                        .clipShape(Capsule())
                                    
                                    // Total Tokens
                                    Text(UsageManager.formatTokens(item.tokens))
                                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                                        .foregroundColor(item.primaryColor)
                                }
                                
                                ModernProgressBar(valuePct: percentage, accentGradient: item.gradient, height: 7)
                                
                                HStack {
                                    Text(String(format: "%.1f%% of total usage", percentage))
                                        .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                                        .foregroundColor(MacTheme.textSecondary)
                                    Spacer()
                                }
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
    }
}

/// Antigravity's shared quota for Claude and GPT models, which is kept out of the
/// Antigravity card so that card only covers Antigravity's own (Gemini) models.
struct AntigravityThirdPartyQuotaCard: View {
    let antigravity: AntigravityUsageData

    var body: some View {
        GlassCard(cornerRadius: 12, padding: 10) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Claude + GPT in Antigravity")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(MacTheme.textPrimary)
                    Spacer()
                    Text("Antigravity")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(MacTheme.antigravityPrimary.opacity(0.18))
                        .foregroundColor(MacTheme.antigravityPrimary)
                        .clipShape(Capsule())
                }

                Text("Quota Antigravity grants for Claude and GPT models")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(MacTheme.textSecondary)

                ForEach(Array(antigravity.thirdPartyQuotaWindows.enumerated()), id: \.element.id) { index, window in
                    if index > 0 { GraphiteDivider() }
                    let label = window.cadence == .fiveHour ? "5-hour window" : "Current week"
                    if let used = window.usedPercent {
                        ProgressBarRow(
                            label: label,
                            valueText: String(format: "%.0f%%", used),
                            progressPct: used,
                            resetText: window.resetText.isEmpty ? nil : window.resetText,
                            accentGradient: progressGradient(usedPct: used)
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

                if !antigravity.hasLiveStatus {
                    Text(antigravity.liveError)
                        .font(.system(size: 10))
                        .foregroundColor(MacTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if let fetchedAt = antigravity.quotaFetchedAt {
                    Text("Updated \(fetchedAt, style: .time)")
                        .font(.system(size: 9))
                        .foregroundColor(MacTheme.textTertiary)
                }
            }
        }
    }
}
