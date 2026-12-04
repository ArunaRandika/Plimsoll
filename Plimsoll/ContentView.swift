import AppKit
import PlimsollCore
import ServiceManagement
import SwiftUI

struct ContentView: View {
    let model: UsageModel
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            let windows = model.snapshot?.windows ?? []
            UsageRow(title: "Session (5h)", window: windows.first { $0.kind == .session5h }, now: model.now)
            UsageRow(title: "Week · all models", window: windows.first { $0.kind == .weekAll }, now: model.now)
            // Plans without a per-model cap have no third line.
            if let modelWindow = windows.first(where: { $0.kind == .weekModel }) {
                UsageRow(title: "Week · \(modelWindow.modelName ?? "model")", window: modelWindow, now: model.now)
            }

            if let snapshot = model.snapshot, snapshot.credentialExpiresSoon(),
               let expiry = snapshot.credentialExpiresAt {
                Label {
                    Text("Sign-in expires \(expiry, style: .relative). Run `claude` to re-authenticate.")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
                .font(.callout)
            }

            if let error = model.lastError {
                Text(error).font(.caption).foregroundStyle(.red).lineLimit(3)
            }

            Divider()

            Toggle("Launch at login", isOn: $launchAtLogin)
                .toggleStyle(.checkbox)
                .onChange(of: launchAtLogin) { _, enabled in
                    do {
                        if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                    } catch {
                        launchAtLogin = SMAppService.mainApp.status == .enabled   // show the real state
                    }
                }

            HStack {
                if let captured = model.snapshot?.capturedAt {
                    Text("Updated \(captured, style: .relative) ago").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    Task { await model.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(model.isRefreshing)
                .help("Refresh")
                Button("Quit") { NSApplication.shared.terminate(nil) }
            }
        }
        .padding()
        .frame(width: 300)
    }
}

struct UsageRow: View {
    let title: String
    let window: UsageWindow?
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                // Missing means unknown, never 0%.
                Text(window.map { "\($0.percent(at: now))%" } ?? "Unknown").monospacedDigit()
            }
            if let window {
                let percent = window.percent(at: now)
                ProgressView(value: Double(min(percent, 100)), total: 100)
                    .tint(Color(nsColor: usageColor(percent)))
                Group {
                    if window.resetsAt <= now {
                        Text("Reset · waiting for new numbers")
                    } else {
                        Text("Resets \(window.resetsAt, style: .relative) · \(window.resetsAt.formatted(date: .abbreviated, time: .shortened))")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            } else {
                ProgressView(value: 0, total: 100).opacity(0.3)
            }
        }
    }
}
