import AppKit
import Observation
import PlimsollDomain

/// Polls for usage, shares each snapshot with the widget, and exposes what the menu bar and dropdown show.
@Observable final class UsageViewModel {
    struct Row: Identifiable {
        let id: UsageWindow.Kind
        let title: String
        let window: UsageWindow?   // nil means unknown, never 0%
    }

    private(set) var snapshot: UsageSnapshot?
    private(set) var lastError: String?
    private(set) var isRefreshing = false
    /// Ticks every poll, even when fetches fail, so passed resets still roll over to 0%.
    private(set) var now = Date.now

    @ObservationIgnored private let fetcher: any UsageFetching
    @ObservationIgnored private let store: any SnapshotStoring
    @ObservationIgnored private let reloadWidgets: () -> Void
    @ObservationIgnored private var reloadPolicy = WidgetReloadPolicy()
    @ObservationIgnored private var isAsleep = false
    @ObservationIgnored private var isStarted = false

    init(fetcher: any UsageFetching, store: any SnapshotStoring, reloadWidgets: @escaping () -> Void) {
        self.fetcher = fetcher
        self.store = store
        self.reloadWidgets = reloadWidgets
        snapshot = store.load()   // show the last known numbers until the first fetch lands
    }

    var highestWindow: UsageWindow? { snapshot?.highestWindow(at: now) }

    var lastUpdated: Date? { snapshot?.capturedAt }

    /// No numbers, or numbers too old to trust (e.g. `claude` stopped working).
    var isStale: Bool { snapshot?.isStale(at: now) ?? true }

    var rows: [Row] {
        var rows = [
            Row(id: .session5h, title: "Session (5h)", window: snapshot?.window(.session5h)),
            Row(id: .weekAll, title: "Week · all models", window: snapshot?.window(.weekAll)),
        ]
        // Plans without a per-model cap have no third line.
        if let modelWindow = snapshot?.window(.weekModel) {
            rows.append(Row(id: .weekModel, title: "Week · \(modelWindow.modelName ?? "model")", window: modelWindow))
        }
        return rows
    }

    /// Set when the Claude sign-in expires within 7 days.
    var credentialExpiry: Date? {
        guard let snapshot, snapshot.credentialExpiresSoon(now: now) else { return nil }
        return snapshot.credentialExpiresAt
    }

    /// Polls every 60 s; pauses while the Mac sleeps and refetches right away on wake.
    /// Runs for the life of the app, so the tasks hold `self` and are never cancelled.
    func start() {
        guard !isStarted else { return }
        isStarted = true
        let center = NSWorkspace.shared.notificationCenter
        Task {
            while true {
                now = .now
                if !isAsleep { await refresh() }
                try? await Task.sleep(for: .seconds(60))
            }
        }
        Task {
            for await _ in center.notifications(named: NSWorkspace.willSleepNotification) { isAsleep = true }
        }
        Task {
            for await _ in center.notifications(named: NSWorkspace.didWakeNotification) {
                isAsleep = false
                await refresh()
            }
        }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        do {
            let snapshot = try await fetcher.fetchSnapshot()
            self.snapshot = snapshot
            now = .now
            lastError = nil
            share(snapshot)
        } catch {
            lastError = String(describing: error)
        }
    }

    /// The widget can't run `claude`, so it only ever sees the stored snapshot.
    private func share(_ snapshot: UsageSnapshot) {
        do {
            try store.save(snapshot)
        } catch {
            lastError = "Couldn't write widget snapshot: \(error.localizedDescription)"
            return
        }
        if reloadPolicy.shouldReload(for: snapshot, at: .now) { reloadWidgets() }
    }
}
