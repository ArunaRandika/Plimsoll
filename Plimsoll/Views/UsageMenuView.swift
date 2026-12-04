import AppKit
import SwiftUI

/// The dropdown under the menu bar item.
struct UsageMenuView: View {
    let viewModel: UsageViewModel
    let launchAtLogin: LaunchAtLoginViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(viewModel.rows) { UsageRowView(row: $0, now: viewModel.now) }

            if let expiry = viewModel.credentialExpiry {
                Label {
                    Text("Sign-in expires \(expiry, style: .relative). Run `claude` to re-authenticate.")
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
                .font(.callout)
            }

            if let error = viewModel.lastError {
                Text(error).font(.caption).foregroundStyle(.red).lineLimit(3)
            }

            Divider()

            Toggle("Launch at login", isOn: Binding(get: { launchAtLogin.isEnabled }, set: { launchAtLogin.setEnabled($0) }))
                .toggleStyle(.checkbox)
            if launchAtLogin.needsApproval {
                HStack {
                    Text("Allow Plimsoll in Login Items to finish.").font(.caption).foregroundStyle(.secondary)
                    Button("Open Settings") { launchAtLogin.openLoginItemsSettings() }.controlSize(.small)
                }
            }

            HStack {
                if let captured = viewModel.lastUpdated {
                    Text("Updated \(captured, style: .relative) ago").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    Task { await viewModel.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(viewModel.isRefreshing)
                .help("Refresh")
                Button("Quit") { NSApplication.shared.terminate(nil) }
            }
        }
        .padding()
        .frame(width: 300)
    }
}

#Preview {
    UsageMenuView(viewModel: .preview, launchAtLogin: LaunchAtLoginViewModel())
}
