//
//  WhatsNewView.swift
//  EmLoad
//
//  Apple-style "What's New" sheet shown once after updating to a new release.
//

import SwiftUI

enum EmLoadWhatsNew {
    /// Hardcoded marker for the upcoming release. The bundle version is left
    /// untouched until v27.3 ships, so this is deliberately independent of it.
    static let identifier = "27.3-beta1"
    static let versionLabel = "EmLoad v27.3 Beta 1"

    private static let lastSeenIdentifierKey = "emload.whatsNew.lastSeenIdentifier"

    static var shouldShow: Bool {
        UserDefaults.standard.string(forKey: lastSeenIdentifierKey) != identifier
    }

    static func markSeen() {
        UserDefaults.standard.set(identifier, forKey: lastSeenIdentifierKey)
    }
}

struct WhatsNewView: View {
    var onContinue: () -> Void

    private let highlights: [Highlight] = [
        Highlight(
            icon: "sparkles",
            title: NSLocalizedString("A refreshed EmLoad", comment: ""),
            detail: NSLocalizedString("A cleaner home screen with quicker access to the apps you care about.", comment: "")
        ),
        Highlight(
            icon: "iphone.and.arrow.forward",
            title: NSLocalizedString("Smoother pairing", comment: ""),
            detail: NSLocalizedString("Pair with EmLoad Desktop and keep your device connected with fewer interruptions.", comment: "")
        ),
        Highlight(
            icon: "bolt.fill",
            title: NSLocalizedString("Faster under the hood", comment: ""),
            detail: NSLocalizedString("Quicker source updates and general stability improvements.", comment: "")
        ),
    ]

    var body: some View {
        ZStack {
            Color(.systemBackground)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    Image(uiImage: UIImage(named: "LaunchIcon") ?? UIImage(systemName: "app.fill")!)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 88, height: 88)
                        .cornerRadius(20)
                        .shadow(color: Color.black.opacity(0.14), radius: 8, y: 4)
                        .padding(.top, 28)

                    VStack(spacing: 6) {
                        Text("What's New")
                            .font(.largeTitle.bold())
                        Text(EmLoadWhatsNew.versionLabel)
                            .font(.subheadline.weight(.medium))
                            .foregroundColor(.secondary)
                    }

                    VStack(alignment: .leading, spacing: 18) {
                        ForEach(highlights) { highlight in
                            HStack(alignment: .top, spacing: 14) {
                                Image(systemName: highlight.icon)
                                    .font(.title3)
                                    .foregroundColor(.accentColor)
                                    .frame(width: 34)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(highlight.title)
                                        .font(.headline)
                                    Text(highlight.detail)
                                        .font(.subheadline)
                                        .foregroundColor(.secondary)
                                }
                            }
                        }
                    }
                    .padding(20)
                    .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 20))

                    Button {
                        EmLoadWhatsNew.markSeen()
                        onContinue()
                    } label: {
                        Text("Continue")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.bottom, 24)
                }
                .padding(.horizontal, 24)
            }
        }
    }
}

private struct Highlight: Identifiable {
    let id = UUID()
    let icon: String
    let title: String
    let detail: String
}
