import AppKit
import PlimsollCore
import SwiftUI
import WidgetKit

@main struct MyApp: App {
    @State private var model = UsageModel()

    var body: some Scene {
        MenuBarExtra {
            ContentView(model: model)
        } label: {
            MenuBarLabel(window: model.highestWindow, now: model.now)
        }
        .menuBarExtraStyle(.window)
    }
}

/// Polls `claude /usage` every 60 s and keeps the last good snapshot.
@MainActor @Observable final class UsageModel {
    private(set) var snapshot: UsageSnapshot?
    private(set) var lastError: String?
    private(set) var isRefreshing = false
    /// Ticks every poll, even when fetches fail, so passed resets still roll over to 0%.
    private(set) var now = Date.now
    private var binary: URL?
    private var lastReload = Date.distantPast
    private var lastReloadSignature: [String] = []

    var highestWindow: UsageWindow? { snapshot?.windows.max { $0.percent(at: now) < $1.percent(at: now) } }

    private var isAsleep = false

    init() {
        Task { [weak self] in
            while let self {
                self.now = .now
                if !self.isAsleep { await self.refresh() }
                try? await Task.sleep(for: .seconds(60))
            }
        }
        // Pause on sleep; refetch right away on wake instead of waiting for the next tick.
        let center = NSWorkspace.shared.notificationCenter
        Task { [weak self] in
            for await _ in center.notifications(named: NSWorkspace.willSleepNotification) { self?.isAsleep = true }
        }
        Task { [weak self] in
            for await _ in center.notifications(named: NSWorkspace.didWakeNotification) {
                guard let self else { return }
                self.isAsleep = false
                await self.refresh()
            }
        }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let cached = binary
        let result = await Task.detached { () -> Result<(URL, UsageSnapshot), Error> in
            // Resolve once; the login-shell fallback is slow.
            guard let binary = cached ?? ClaudeCLI.resolveBinary() else { return .failure(ClaudeCLIError.notFound) }
            return Result { (binary, try ClaudeCLI.fetchSnapshot(binary: binary)) }
        }.value

        switch result {
        case .success(let (binary, snapshot)):
            self.binary = binary
            self.snapshot = snapshot
            lastError = nil
            writeForWidget(snapshot)
        case .failure(let error):
            binary = nil   // re-resolve next time in case claude moved
            lastError = String(describing: error)
        }
    }

    /// The widget can't run `claude`, so it only ever sees this file.
    private func writeForWidget(_ snapshot: UsageSnapshot) {
        let file = PlimsollPaths.snapshotFile
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try SnapshotCodec.encode(snapshot).write(to: file, options: .atomic)   // temp file + rename
        } catch {
            lastError = "Couldn't write widget snapshot: \(error.localizedDescription)"
            return
        }

        // Reload only when a whole percent or reset time changed, at most once a minute. WidgetKit budgets
        // background reloads, so no heartbeat; the widget refreshes itself as a fallback.
        let signature = snapshot.windows.map { "\($0.kind)\($0.percent(at: snapshot.capturedAt))\($0.resetsAt.timeIntervalSince1970)" }
        guard Date.now.timeIntervalSince(lastReload) >= 60, signature != lastReloadSignature else { return }
        lastReloadSignature = signature
        lastReload = .now
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// Green < 50, yellow < 75, orange < 90, red otherwise.
func usageColor(_ percent: Int) -> NSColor {
    switch percent {
    case ..<50: .systemGreen
    case ..<75: .systemYellow
    case ..<90: .systemOrange
    default: .systemRed
    }
}

func shortLabel(_ window: UsageWindow) -> String {
    switch window.kind {
    case .session5h: "5h"
    case .weekAll: "wk"
    case .weekModel: window.modelName ?? "wk"
    }
}

struct MenuBarLabel: View {
    let window: UsageWindow?
    let now: Date

    var body: some View {
        if let window {
            let percent = window.percent(at: now)
            Image(nsImage: dot(usageColor(percent)))
            Text("\(shortLabel(window)) \(percent)%")
        } else {
            Image(nsImage: dot(.systemGray))
            Text("5h --")
        }
    }

    /// Non-template image so the menu bar keeps the color.
    private func dot(_ color: NSColor) -> NSImage {
        let image = NSImage(size: NSSize(width: 8, height: 8), flipped: false) { rect in
            color.setFill()
            NSBezierPath(ovalIn: rect).fill()
            return true
        }
        image.isTemplate = false
        return image
    }
}
