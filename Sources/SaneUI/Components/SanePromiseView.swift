import SwiftUI

/// The Sane Promise page — shared philosophy section used in onboarding across all SaneApps.
///
/// Displays the 2 Timothy 1:7 scripture with three pillar cards (Power, Love, Sound Mind).
/// Title is standardized as "Our Sane Philosophy" for consistency across apps.
///
/// ```swift
/// // Default descriptions:
/// SanePromiseView(appName: "SaneBar")
///
/// // Custom pillar descriptions:
/// SanePromiseView(
///     appName: "SaneClip",
///     powerLines: ["Your clipboard never leaves your Mac.", "End-to-end encrypted.", "Open source."],
///     loveLines: ["Built to serve you.", "Pay once, yours forever.", "No subscriptions. No ads."],
///     soundMindLines: ["No clutter.", "Clean and focused.", "Does one thing well."]
/// )
/// ```
public struct SanePromiseView: View {
    private let powerLines: [String]
    private let loveLines: [String]
    private let soundMindLines: [String]

    public init(
        appName _: String,
        powerLines: [String] = [
            "Your data stays on your device.",
            "100% transparent code.",
            "Actively maintained."
        ],
        loveLines: [String] = SanePromiseView.loveLines(
            for: LicenseService.runtimeDistributionChannel() ?? .direct
        ),
        soundMindLines: [String] = [
            "Calm and focused.",
            "Does one thing well.",
            "No clutter."
        ]
    ) {
        self.powerLines = powerLines
        self.loveLines = loveLines
        self.soundMindLines = soundMindLines
    }

    /// The Love pillar's lines for a distribution channel.
    ///
    /// Direct and App Store builds are one-time purchases, so they keep "Pay once" and "No subscriptions".
    /// Free apps set `SANEAPPS_OPEN_SOURCE` at launch and never mention paying.
    /// Setapp is a subscription service, so that build makes no price or subscription claim.
    public static func loveLines(
        for channel: SaneDistributionChannel,
        isFree: Bool = UserDefaults.standard.bool(forKey: "SANEAPPS_OPEN_SOURCE")
    ) -> [String] {
        if isFree, channel != .setapp {
            return ["Built to serve you.", "Free. Every feature included.", "No subscriptions. No ads."]
        }
        return switch channel {
        case .setapp:
            ["Built to serve you.", "Every feature included.", "No ads."]
        case .direct, .appStore:
            ["Built to serve you.", "Pay once, yours forever.", "No subscriptions. No ads."]
        }
    }

    public var body: some View {
        VStack(spacing: 20) {
            // Title
            Text("Our Sane Philosophy")
                .font(.system(size: 28, weight: .bold, design: .serif))
                .foregroundStyle(.white)

            // Scripture
            VStack(spacing: 6) {
                Text("\"For God has not given us a spirit of fear,")
                    .font(.system(size: 15, design: .serif))
                    .foregroundStyle(.white)
                (Text("but of ").foregroundColor(.white) +
                    Text("power").foregroundColor(.yellow) +
                    Text(" and of ").foregroundColor(.white) +
                    Text("love").foregroundColor(.red) +
                    Text(" and of a ").foregroundColor(.white) +
                    Text("sound mind").foregroundColor(.cyan) +
                    Text(".\"").foregroundColor(.white))
                    .font(.system(size: 15, design: .serif))
                Text("\u{2014} 2 Timothy 1:7")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
            }

            // Three pillars
            HStack(spacing: 14) {
                SanePillarCard(
                    icon: "bolt.fill", color: .yellow, title: "Power",
                    lines: powerLines
                )
                SanePillarCard(
                    icon: "heart.fill", color: .red, title: "Love",
                    lines: loveLines
                )
                SanePillarCard(
                    icon: "brain.head.profile", color: .cyan, title: "Sound Mind",
                    lines: soundMindLines
                )
            }
            .padding(.horizontal, 12)
            .padding(.top, 4)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
    }
}

// MARK: - Pillar Card

/// A single pillar card in the Sane Promise view.
/// Can be used standalone if an app needs individual pillar cards elsewhere.
public struct SanePillarCard: View {
    private let icon: String
    private let color: Color
    private let title: String
    private let lines: [String]

    private let cardBg = Color(red: 0.08, green: 0.10, blue: 0.18)

    public init(icon: String, color: Color, title: String, lines: [String]) {
        self.icon = icon
        self.color = color
        self.title = title
        self.lines = lines
    }

    public var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 28))
                .foregroundStyle(color)
                .frame(height: 34)
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)

            VStack(alignment: .leading, spacing: 4) {
                ForEach(lines, id: \.self) { line in
                    HStack(alignment: .top, spacing: 5) {
                        Image(systemName: "checkmark")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.green)
                            .frame(width: 12)
                            .padding(.top, 2)
                Text(line)
                            .font(.system(size: 14))
                            .foregroundStyle(.white)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .padding(.horizontal, 12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(cardBg)
                .overlay(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.saneAccent.opacity(0.2), lineWidth: 1)
                )
                .shadow(color: Color.saneAccent.opacity(0.1), radius: 8, x: 0, y: 3)
        )
    }
}
