import AppKit
import SwiftUI

/// First run, in the Hourscape welcome language: a large app icon, one quiet
/// card of line-icon rows (permission plus the three ideas behind Sparrow),
/// and a glass action bar. No colour tiles; the only colour is the functional
/// permission status.
struct WelcomeView: View {
    @EnvironmentObject private var state: AppState

    var body: some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(height: 40)

            ScrollView {
                VStack(spacing: 18) {
                    hero
                    infoCard
                    footnote
                }
                .padding(.horizontal, 30)
                .padding(.bottom, 12)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.never)
            .scrollContentBackground(.hidden)

            bottomBar
                .padding(.horizontal, 30)
                .padding(.bottom, 28)
        }
        .background(WindowBackdrop())
        .overlay(alignment: .top) {
            WindowDragArea()
                .frame(height: 28)
        }
        .tint(Chrome.accent)
        .environment(\.locale, state.locale)
        .onAppear { state.refreshTrust() }
    }

    // MARK: - Hero

    private var hero: some View {
        VStack(spacing: 18) {
            if let icon = NSApp.applicationIconImage {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 92, height: 92)
                    .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .shadow(color: .black.opacity(0.22), radius: 18, y: 8)
            } else {
                SymbolTile(symbol: "rectangle.split.2x1", size: 92)
            }

            VStack(spacing: 4) {
                Text("Sparrow")
                    .font(.system(size: 30, weight: .bold))
                Text("Fixed zones on every display — arranged how you work.")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    // MARK: - Rows

    private var infoCard: some View {
        GlassCard(padding: 6, cornerRadius: 16, tintOpacity: 0.10) {
            VStack(alignment: .leading, spacing: 0) {
                permissionRow
                rowDivider
                row(
                    symbol: "square.grid.2x2",
                    title: "Any zones you want",
                    detail: "Split a display in halves, thirds or a dashboard — or draw your own rectangles anywhere."
                )
                rowDivider
                row(
                    symbol: "display.2",
                    title: "Every display remembers",
                    detail: "Layouts are keyed to the display itself, so unplugging one never costs its arrangement."
                )
                rowDivider
                row(
                    symbol: "rectangle.3.group",
                    title: "Overlay or muscle memory",
                    detail: "Summon numbered zones on all screens, click one, or use the number keys."
                )
            }
        }
    }

    private var permissionRow: some View {
        HStack(alignment: .top, spacing: 11) {
            SymbolTile(symbol: state.axTrusted ? "checkmark.shield" : "hand.raised")

            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(state.axTrusted ? "Accessibility is granted" : "One permission to start"))
                    .font(.system(size: 11.5, weight: .semibold))
                Text(LocalizedStringKey(state.axTrusted
                     ? "Sparrow can read window frames and place them inside your zones."
                     : "macOS requires Accessibility access before any app can move another app's windows. Without it the editor and overlay still work."))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            if state.axTrusted {
                StatusBadge(text: L10n.t("Granted"), tint: Chrome.success)
                    .padding(.top, 2)
            } else {
                Button {
                    state.requestAccessibility()
                } label: {
                    Text("Grant")
                }
                .buttonStyle(.glassPill(prominent: true, height: 24))
                .padding(.top, 1)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private func row(symbol: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            SymbolTile(symbol: symbol)
            VStack(alignment: .leading, spacing: 2) {
                Text(LocalizedStringKey(title))
                    .font(.system(size: 11.5, weight: .semibold))
                Text(LocalizedStringKey(detail))
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var rowDivider: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.07))
            .frame(height: 0.5)
            .padding(.horizontal, 10)
    }

    // MARK: - Bottom

    private var footnote: some View {
        Text("Sparrow lives in the menu bar. Click its icon any time; ⌃⌥E opens this editor.")
            .font(.system(size: 10))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var bottomBar: some View {
        HStack(spacing: 10) {
            Button {
                markOnboardedAndClose()
            } label: {
                Text("Later")
            }
            .buttonStyle(.glassPill(height: 28))
            .frame(width: 90)

            Spacer()

            Text(verbatim: "\(versionText) · macOS 26+")
                .font(.system(size: 9))
                .foregroundStyle(.tertiary)

            Spacer()

            Button {
                markOnboardedAndClose()
                state.openEditor()
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Open the zone editor")
                }
            }
            .buttonStyle(.glassPill(prominent: true, height: 28))
            .keyboardShortcut(.defaultAction)
            .frame(width: 160)
        }
    }

    private var versionText: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    private func markOnboardedAndClose() {
        state.markOnboarded()
        NSApp.keyWindow?.performClose(nil)
    }
}