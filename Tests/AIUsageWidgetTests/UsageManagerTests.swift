import XCTest
@testable import AIUsageWidget

final class UsageManagerTests: XCTestCase {
    private var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    func testCombinedPointsCoverFourteenDaysEndingToday() throws {
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-07-19T12:00:00Z"))
        let points = UsageManager.computeCombinedPoints(
            claude: ClaudeUsageData(),
            codex: CodexUsageData(),
            now: now,
            calendar: utcCalendar
        )

        XCTAssertEqual(points.count, 14)
        XCTAssertEqual(points.first?.date, "2026-07-06")
        XCTAssertEqual(points.last?.date, "2026-07-19")
    }

    func testCombinedPointsAggregateDuplicateDatesAndIgnoreFutureWindowShift() throws {
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-07-19T12:00:00Z"))
        var claude = ClaudeUsageData()
        claude.dailyModelTokens = [
            ClaudeDailyModelTokens(date: "2026-07-19", tokensByModel: ["a": 10]),
            ClaudeDailyModelTokens(date: "2026-07-19", tokensByModel: ["b": 15]),
            ClaudeDailyModelTokens(date: "2099-01-01", tokensByModel: ["future": 99])
        ]
        var codex = CodexUsageData()
        codex.dailyUsage = [
            CodexDailyUsage(date: "2026-07-19", sessionCount: 1, tokensUsed: 20),
            CodexDailyUsage(date: "2026-07-19", sessionCount: 2, tokensUsed: 30)
        ]

        let points = UsageManager.computeCombinedPoints(
            claude: claude,
            codex: codex,
            now: now,
            calendar: utcCalendar
        )

        XCTAssertEqual(points.last?.date, "2026-07-19")
        XCTAssertEqual(points.last?.claudeTokens, 25)
        XCTAssertEqual(points.last?.codexTokens, 50)
        XCTAssertEqual(points.last?.codexSessions, 3)
    }

    func testTodayUsageRequiresAnExactDateMatch() {
        var codex = CodexUsageData()
        codex.dailyUsage = [
            CodexDailyUsage(date: "2099-01-01", sessionCount: 1, tokensUsed: 100)
        ]

        XCTAssertNil(codex.todayUsage)
        XCTAssertEqual(codex.todayTokens, 0)
    }

    func testApplyResetCreditsParsesAvailableCreditsWithSequentialIndices() {
        let samplePayload: [String: Any] = [
            "availableCount": 2,
            "credits": [
                [
                    "id": "c1",
                    "status": "used",
                    "title": "Used reset"
                ],
                [
                    "id": "c2",
                    "status": "AVAILABLE",
                    "expiresAt": 1785529424.0,
                    "title": "Full reset"
                ],
                [
                    "id": "c3",
                    "status": "available",
                    "expiresAt": 1786557880.0,
                    "title": "Bonus reset"
                ]
            ]
        ]

        var data = CodexUsageData()
        CodexDataReader.shared.applyResetCredits(samplePayload, to: &data)

        XCTAssertEqual(data.availableResetCreditsCount, 2)
        XCTAssertEqual(data.availableResetsCount, 2)
        XCTAssertTrue(data.hasResetsAvailable)
        XCTAssertEqual(data.resets.count, 2)
        XCTAssertEqual(data.resets[0].index, 1)
        XCTAssertEqual(data.resets[0].name, "Full reset")
        XCTAssertEqual(data.resets[1].index, 2)
        XCTAssertEqual(data.resets[1].name, "Bonus reset")
    }

    func testApplyRateLimitsMapsCurrentCodexWindowsByDuration() {
        let samplePayload: [String: Any] = [
            "primary": [
                "usedPercent": 47,
                "windowDurationMins": 300,
                "resetsAt": 1_788_691_661
            ],
            "secondary": [
                "usedPercent": 28,
                "windowDurationMins": 10_080,
                "resetsAt": 1_788_768_725
            ]
        ]

        var data = CodexUsageData()
        CodexDataReader.shared.applyRateLimits(samplePayload, to: &data)

        XCTAssertEqual(data.fiveHourLimitUsedPct, 47)
        XCTAssertEqual(data.weeklyLimitUsedPct, 28)
        XCTAssertFalse(data.fiveHourLimitResetText.isEmpty)
        XCTAssertFalse(data.weeklyLimitResetText.isEmpty)
    }

    func testSessionLogFallbackIgnoresWindowsThatAlreadyReset() {
        let reader = CodexDataReader(
            customPath: "/nonexistent/codex/auth.json",
            now: { Date(timeIntervalSince1970: 1_800_000_000) }
        )
        let expired: [String: Any] = [
            "primary": ["used_percent": 4, "window_minutes": 300, "resets_at": 1_788_691_661],
            "secondary": ["used_percent": 10, "window_minutes": 10_080, "resets_at": 1_799_999_000]
        ]
        var data = CodexUsageData()
        reader.applyRateLimits(expired, to: &data, onlyIfMissing: true)
        XCTAssertNil(data.fiveHourLimitUsedPct)
        XCTAssertNil(data.weeklyLimitUsedPct)

        let current: [String: Any] = [
            "secondary": ["used_percent": 10, "window_minutes": 10_080, "resets_at": 1_800_100_000]
        ]
        reader.applyRateLimits(current, to: &data, onlyIfMissing: true)
        XCTAssertEqual(data.weeklyLimitUsedPct, 10)
    }

    func testApplyRateLimitsSupportsSessionLogFieldNames() {
        let samplePayload: [String: Any] = [
            "primary": [
                "used_percent": 12.5,
                "window_minutes": 300,
                "resets_at": 1_788_691_661
            ],
            "secondary": [
                "used_percent": 63.5,
                "window_minutes": 10_080,
                "resets_at": 1_788_768_725
            ]
        ]

        var data = CodexUsageData()
        CodexDataReader.shared.applyRateLimits(samplePayload, to: &data)

        XCTAssertEqual(data.fiveHourLimitUsedPct, 12.5)
        XCTAssertEqual(data.weeklyLimitUsedPct, 63.5)
    }

    func testRateLimitDurationOverridesPrimarySecondaryPosition() {
        let samplePayload: [String: Any] = [
            "primary": [
                "usedPercent": 70,
                "windowDurationMins": 10_080
            ],
            "secondary": [
                "usedPercent": 20,
                "windowDurationMins": 300
            ]
        ]

        var data = CodexUsageData()
        CodexDataReader.shared.applyRateLimits(samplePayload, to: &data)

        XCTAssertEqual(data.fiveHourLimitUsedPct, 20)
        XCTAssertEqual(data.weeklyLimitUsedPct, 70)
    }

    func testMenuBarUsesWeeklyPercentUsedForBothProviders() {
        var claude = ClaudeUsageData()
        claude.sessionUsedPct = 81
        claude.weekAllModelsPct = 36

        var codex = CodexUsageData()
        codex.fiveHourLimitUsedPct = 74
        codex.weeklyLimitUsedPct = 29

        XCTAssertEqual(UsageManager.claudeWeeklyMenuBarText(for: claude), "36%")
        XCTAssertEqual(UsageManager.codexWeeklyMenuBarText(for: codex), "29%")
    }

    func testAntigravityQuotaSummaryMapsFamiliesAndCadences() {
        let payload: [String: Any] = [
            "response": [
                "groups": [
                    [
                        "displayName": "Gemini Models",
                        "buckets": [
                            ["bucketId": "five_hour", "remainingFraction": 0.65, "resetTime": "2026-09-20T12:00:00Z"],
                            ["bucketId": "weekly", "remainingFraction": 0.25, "description": "resets Sunday"]
                        ]
                    ],
                    [
                        "displayName": "Claude and GPT models",
                        "buckets": [
                            ["displayName": "Weekly limit", "remainingFraction": 0.50]
                        ]
                    ]
                ]
            ]
        ]

        var data = AntigravityUsageData()
        XCTAssertTrue(AntigravityDataReader.shared.applyQuotaSummary(payload, source: "fixture", to: &data))
        XCTAssertTrue(data.hasLiveStatus)
        XCTAssertEqual(data.quotaWindows.count, 3)
        XCTAssertEqual(data.weeklyUsedPercent, 75)
        XCTAssertEqual(UsageManager.antigravityWeeklyMenuBarText(for: data), "75%")
        XCTAssertTrue(data.quotaWindows.contains { $0.family == "Claude + GPT" && $0.cadence == .weekly })
        XCTAssertEqual(data.nativeQuotaWindows.map(\.family), ["Gemini", "Gemini"])
        XCTAssertEqual(data.thirdPartyQuotaWindows.map(\.id), ["Claude + GPT-Weekly"])
        XCTAssertEqual(data.quotaWindows.first { $0.family == "Gemini" && $0.cadence == .weekly }?.remainingPercent, 25)
        XCTAssertEqual(data.quotaWindows.first { $0.family == "Gemini" && $0.cadence == .fiveHour }?.remainingPercent, 65)
    }

    func testAntigravityMenuBarRequiresFreshWeeklyQuota() {
        var data = AntigravityUsageData()
        data.quotaWindows = [
            AntigravityQuotaWindow(family: "Gemini", cadence: .fiveHour, remainingPercent: 20, resetText: "")
        ]
        data.hasLiveStatus = true
        XCTAssertNil(UsageManager.antigravityWeeklyMenuBarText(for: data))

        data.quotaWindows.append(
            AntigravityQuotaWindow(family: "Gemini", cadence: .weekly, remainingPercent: 57.6, resetText: "")
        )
        XCTAssertEqual(UsageManager.antigravityWeeklyMenuBarText(for: data), "42%")
        data.hasLiveStatus = false
        XCTAssertNil(UsageManager.antigravityWeeklyMenuBarText(for: data))
    }

    func testCombinedPointsIncludeAntigravityUsage() throws {
        let now = try XCTUnwrap(ISO8601DateFormatter().date(from: "2026-07-19T12:00:00Z"))
        var antigravity = AntigravityUsageData()
        antigravity.dailyUsage = [
            AntigravityDailyUsage(date: "2026-07-19", sessionCount: 2, tokensUsed: 123)
        ]
        let points = UsageManager.computeCombinedPoints(
            claude: ClaudeUsageData(),
            codex: CodexUsageData(),
            antigravity: antigravity,
            now: now,
            calendar: utcCalendar
        )

        XCTAssertEqual(points.last?.antigravityTokens, 123)
        XCTAssertEqual(points.last?.antigravitySessions, 2)
        XCTAssertEqual(points.last?.totalTokens, 123)
    }

    func testAntigravityCLIFallbackCannotOpenBrowserAndBacksOffAfterFailure() {
        let agy = "/usr/bin/true" // any executable stands in for agy
        var commands: [[String]] = []
        var clock = Date(timeIntervalSince1970: 1_000_000)
        let reader = AntigravityDataReader(
            historyRoots: [],
            agyPaths: [agy],
            commandRunner: { executable, arguments, _, _ in
                commands.append([executable] + arguments)
                return ""
            },
            now: { clock }
        )

        // A failed agy call (e.g. expired login) must not be retried every timer tick.
        for _ in 0..<2 {
            let data = reader.fetchUsageData()
            XCTAssertFalse(data.hasLiveStatus)
            XCTAssertEqual(data.liveError, "Open Antigravity to read live quotas")
        }
        XCTAssertEqual(commands.map(\.first), ["/bin/ps", "/usr/bin/env", "/bin/ps"])
        XCTAssertEqual(Array(commands[1].prefix(3)), ["/usr/bin/env", "PATH=/var/empty", agy])

        clock.addTimeInterval(AntigravityDataReader.cliFailureBackoff)
        _ = reader.fetchUsageData()
        XCTAssertEqual(commands.last?.first, "/usr/bin/env")
    }

    func testAntigravityCLIUsageMapsFamiliesAndCadences() throws {
        let payload: [String: Any] = [
            "status": "SUCCESS",
            "command": ["data": ["groups": [
                ["name": "Gemini Models", "buckets": [
                    ["id": "gemini-weekly", "name": "Weekly Limit Remaining", "window": "weekly", "remaining_fraction": 0.91],
                    ["id": "gemini-5h", "name": "Five Hour Limit Remaining", "remaining_fraction": 0.975]
                ]],
                ["name": "Claude and GPT models", "buckets": [
                    ["name": "Weekly Limit Remaining", "remaining_fraction": 1, "reset_time": "1970-01-01T00:00:00Z"]
                ]]
            ]]]
        ]
        let windows = try XCTUnwrap(AntigravityDataReader(historyRoots: []).parseCLIUsage(payload))
        XCTAssertEqual(windows.map(\.id), ["Claude + GPT-Weekly", "Gemini-5-hour", "Gemini-Weekly"])
        XCTAssertEqual(windows[2].usedPercent ?? -1, 9, accuracy: 0.001)
        XCTAssertEqual(windows[0].resetText, "")

        var data = AntigravityUsageData()
        data.quotaWindows = windows
        data.hasLiveStatus = true
        XCTAssertEqual(UsageManager.antigravityWeeklyMenuBarText(for: data), "9%")
    }

    func testResetTextMatchesClaudeWording() throws {
        let zone = try XCTUnwrap(TimeZone(identifier: "America/Sao_Paulo"))
        // 2026-12-02 21:30 UTC = 18:30 in São Paulo (UTC-3)
        let halfHour = Date(timeIntervalSince1970: 1_796_247_000)
        XCTAssertEqual(
            ResetTextFormatter.resetsText(halfHour, timeZone: zone),
            "resets Dec 2 at 6:30pm (America/Sao_Paulo)"
        )
        let onTheHour = halfHour.addingTimeInterval(2 * 86_400 - 7.5 * 3_600)
        XCTAssertEqual(
            ResetTextFormatter.resetsText(onTheHour, timeZone: zone),
            "resets Dec 4 at 11am (America/Sao_Paulo)"
        )
    }

    func testAntigravityLocalIntegrationWhenRequested() throws {
        guard ProcessInfo.processInfo.environment["ANTIGRAVITY_INTEGRATION"] == "1" else {
            throw XCTSkip("Set ANTIGRAVITY_INTEGRATION=1 while Antigravity is running")
        }
        let data = AntigravityDataReader.shared.fetchUsageData()
        XCTAssertTrue(data.hasLiveStatus, data.liveError)
        XCTAssertTrue(["Antigravity", "Antigravity IDE"].contains(data.liveSource))
        XCTAssertFalse(data.quotaWindows.isEmpty)
        XCTAssertTrue(data.quotaWindows.contains { $0.cadence == .weekly })
        XCTAssertTrue(data.quotaWindows.contains { $0.cadence == .fiveHour })
        XCTAssertGreaterThan(data.totalTokens, 0, data.historyDiagnostic)
        XCTAssertFalse(data.modelUsage.isEmpty, data.historyDiagnostic)
        let recentCutoff = Calendar.current.date(byAdding: .day, value: -14, to: Date())!
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        XCTAssertTrue(
            data.dailyUsage.contains { item in
                guard let date = formatter.date(from: item.date) else { return false }
                return date >= recentCutoff
            },
            data.historyDiagnostic
        )
    }
}
