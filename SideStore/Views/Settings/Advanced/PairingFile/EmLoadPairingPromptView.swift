//
//  EmLoadPairingPromptView.swift
//  EmLoad
//
//  Replaces the legacy pairing-file alert with a guided EmLoad Desktop flow.
//

import SwiftUI
import UniformTypeIdentifiers

struct EmLoadPairingPromptView: View {
    let isRetry: Bool
    let onComplete: (URL?) -> Void

    @State private var appeared = false
    @State private var showSteps = false
    @State private var showImporter = false
    @State private var statusMessage: String?
    @State private var isWaitingForDesktop = false
    @State private var didComplete = false
    @StateObject private var desktopBrowser = DesktopServiceBrowser()

    private let contentTypes: [UTType] = PairingFileManager.supportedContentTypes

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()

            VStack(spacing: 24) {
                Spacer(minLength: 20)

                icon
                title
                subtitle

                if showSteps {
                    steps
                }

                Spacer(minLength: 12)

                buttons
                if let statusMessage {
                    Text(statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                Text("You can pair later from Settings → Pairing File Management.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 24)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 0.5)) { appeared = true }
        }
        .task {
            desktopBrowser.start()
            // The Desktop may have paired while this screen was closed.
            _ = adoptPlacedPairingFile()
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: contentTypes, allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                do {
                    try PairingFileManager.shared.importPairingFile(from: url)
                    UserDefaults.standard.didPairWithEmLoadDesktop = true
                    onComplete(url)
                } catch {
                    statusMessage = String(format: NSLocalizedString("Could not import pairing file: %@", comment: ""), error.localizedDescription)
                }
            case .failure(let error):
                statusMessage = error.localizedDescription
            }
        }
    }

    private var icon: some View {
        Image(uiImage: UIImage(named: "LaunchIcon") ?? UIImage(systemName: "app.fill")!)
            .resizable()
            .scaledToFit()
            .frame(width: 96, height: 96)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(radius: 12, y: 6)
            .fadeUp(appeared, delay: 0.05)
    }

    private var title: some View {
        Text(isRetry ? "Pairing File Needed" : "Pair with EmLoad")
            .font(.largeTitle.bold())
            .foregroundStyle(.primary)
            .multilineTextAlignment(.center)
            .fadeUp(appeared, delay: 0.12)
    }

    private var subtitle: some View {
        VStack(spacing: 6) {
            Text(isRetry
                 ? "That pairing file could not be used. Pair again with EmLoad Desktop."
                 : "EmLoad Desktop can pair your iPhone or iPad and hand the pairing file straight to EmLoad.")
                .font(.body)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if desktopBrowser.isDesktopAvailable {
                Label("EmLoad Desktop is open on your network", systemImage: "checkmark.circle.fill")
                    .font(.footnote)
                    .foregroundStyle(.green)
            }
        }
        .fadeUp(appeared, delay: 0.19)
    }

    private var steps: some View {
        VStack(alignment: .leading, spacing: 12) {
            step("1", "Open EmLoad Desktop on your Mac and connect this device by USB.")
            step("2", "In Settings → Certificates → Pair to iOS, tap “Import Pairing File”.")
            step("3", "This screen detects the pairing file and keeps it private in EmLoad.")
            step("4", "You can replace it any time in Pairing File Management.")
        }
        .padding(18)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .fadeUp(appeared, delay: 0.26)
    }

    private func step(_ number: String, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(number)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 22, height: 22)
                .background(Color.accentColor, in: Circle())
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.primary)
            Spacer(minLength: 0)
        }
    }

    private var buttons: some View {
        VStack(spacing: 10) {
            SwiftUI.Button {
                if !showSteps {
                    withAnimation { showSteps = true }
                    startReceivingFromDesktop()
                } else if !isWaitingForDesktop {
                    showImporter = true
                }
            } label: {
                Text(buttonTitle)
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.borderedProminent)
            .tint(Color(uiColor: .systemBlue))
            .disabled(isWaitingForDesktop)

            SwiftUI.Button {
                onComplete(nil)
            } label: {
                Text("Not Now")
                    .font(.subheadline.weight(.medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
        }
        .fadeUp(appeared, delay: 0.34)
    }

    private var buttonTitle: String {
        if isWaitingForDesktop { return "Waiting for EmLoad Desktop…" }
        return showSteps ? "Select Pairing File" : "Pair with EmLoad Desktop"
    }

    /// Adopt a pairing file that EmLoad Desktop placed in our Documents
    /// container, keeping it private to this app.
    @discardableResult
    private func adoptPlacedPairingFile() -> Bool {
        guard !didComplete, PairingFileManager.shared.adoptPlacedPairingFile() != nil else { return false }
        didComplete = true
        UserDefaults.standard.didPairWithEmLoadDesktop = true
        statusMessage = NSLocalizedString("Pairing file received from EmLoad Desktop and saved privately.", comment: "")
        onComplete(nil)
        return true
    }

    private func startReceivingFromDesktop() {
        guard !isWaitingForDesktop else { return }
        isWaitingForDesktop = true
        Task { @MainActor in
            // Poll for up to five minutes; EmLoad Desktop places the file
            // directly into this app's Documents container over USB.
            for _ in 0..<300 {
                if Task.isCancelled { break }
                if adoptPlacedPairingFile() {
                    isWaitingForDesktop = false
                    return
                }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
            isWaitingForDesktop = false
            statusMessage = NSLocalizedString("Still waiting. You can select the pairing file manually.", comment: "")
        }
    }
}

/// Watches for the Bonjour marker published by a running EmLoad Desktop so the
/// pairing screen can tell the user their Mac is available.
private final class DesktopServiceBrowser: NSObject, ObservableObject, NetServiceBrowserDelegate {
    @Published private(set) var isDesktopAvailable = false
    private let browser = NetServiceBrowser()

    override init() {
        super.init()
        browser.delegate = self
    }

    func start() {
        browser.searchForServices(ofType: "_emloaddesktop._tcp.", inDomain: "local.")
    }

    deinit {
        browser.stop()
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        isDesktopAvailable = true
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        isDesktopAvailable = false
    }
}

private extension View {
    func fadeUp(_ appeared: Bool, delay: Double) -> some View {
        self
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 24)
            .animation(.easeOut(duration: 0.55).delay(delay), value: appeared)
    }
}
