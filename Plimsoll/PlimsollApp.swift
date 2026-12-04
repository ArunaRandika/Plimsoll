import PlimsollCLI
import PlimsollStorage
import SwiftUI
import WidgetKit

/// Composition root: the only place that knows the concrete fetcher, store and widget center.
@main struct PlimsollApp: App {
    private let viewModel: UsageViewModel
    private let launchAtLogin = LaunchAtLoginViewModel()

    init() {
        viewModel = UsageViewModel(
            fetcher: ClaudeUsageFetcher(),
            store: SnapshotFileStore(),
            reloadWidgets: { WidgetCenter.shared.reloadAllTimelines() })
        viewModel.start()
    }

    var body: some Scene {
        MenuBarExtra {
            UsageMenuView(viewModel: viewModel, launchAtLogin: launchAtLogin)
        } label: {
            MenuBarLabel(window: viewModel.highestWindow, now: viewModel.now, isStale: viewModel.isStale)
        }
        .menuBarExtraStyle(.window)
    }
}
