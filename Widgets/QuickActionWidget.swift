import SwiftUI
import WidgetKit

struct QuickActionEntry: TimelineEntry {
    let date: Date
}

struct QuickActionProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuickActionEntry {
        QuickActionEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (QuickActionEntry) -> Void) {
        completion(QuickActionEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuickActionEntry>) -> Void) {
        let entry = QuickActionEntry(date: .now)
        completion(Timeline(entries: [entry], policy: .never))
    }
}

struct QuickActionWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode

    private let scanURL = URL(string: "financetracker://scan-screenshot")!
    private let addURL = URL(string: "financetracker://add-transaction")!
    private let brandGreen = Color(red: 5/255, green: 76/255, blue: 57/255)
    private let accentGreen = Color(red: 15/255, green: 118/255, blue: 110/255)

    private var isFullColor: Bool {
        renderingMode == .fullColor
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "doc.viewfinder")
                    .font(.title3.weight(.semibold))
            }
            .widgetURL(scanURL)

        case .accessoryRectangular:
            HStack(spacing: 8) {
                Image(systemName: "doc.viewfinder")
                    .font(.title3.weight(.semibold))
                VStack(alignment: .leading, spacing: 2) {
                    Text("keping")
                        .font(.headline)
                    Text("Scan Struk Cepat")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .widgetURL(scanURL)

        case .systemMedium:
            VStack(alignment: .leading, spacing: 12) {
                headerRow

                HStack(spacing: 10) {
                    Link(destination: scanURL) {
                        actionPill(
                            title: "Scan Struk",
                            systemImage: "doc.viewfinder",
                            isPrimary: true
                        )
                    }

                    Link(destination: addURL) {
                        actionPill(
                            title: "Input Manual",
                            systemImage: "square.and.pencil",
                            isPrimary: false
                        )
                    }
                }
            }
            .containerBackground(for: .widget) {
                if isFullColor {
                    Color(.systemBackground)
                } else {
                    Color.clear
                }
            }

        default:
            VStack(alignment: .leading, spacing: 10) {
                headerRow
                Spacer(minLength: 4)
                VStack(alignment: .leading, spacing: 4) {
                    Image(systemName: "doc.viewfinder")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(isFullColor ? accentGreen : .primary)
                        .widgetAccentable()

                    Text("Scan Struk")
                        .font(.headline)
                        .foregroundStyle(.primary)

                    Text("Catat cepat offline")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .widgetURL(scanURL)
            .containerBackground(for: .widget) {
                if isFullColor {
                    Color(.systemBackground)
                } else {
                    Color.clear
                }
            }
        }
    }

    private var headerRow: some View {
        HStack(spacing: 6) {
            if isFullColor {
                Image("KepingLogo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 22, height: 22)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
            } else {
                Image(systemName: "wallet.pass.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .widgetAccentable()
            }

            Text("keping")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.primary)

            Spacer()
        }
    }

    @ViewBuilder
    private func actionPill(title: String, systemImage: String, isPrimary: Bool) -> some View {
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .font(.subheadline.weight(.semibold))
            Text(title)
                .font(.subheadline.weight(.semibold))
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.vertical, 12)
        .padding(.horizontal, 10)
        .foregroundStyle(isFullColor && isPrimary ? .white : .primary)
        .background {
            if isFullColor {
                RoundedRectangle(cornerRadius: 12)
                    .fill(isPrimary ? brandGreen : Color(.secondarySystemBackground))
            } else {
                RoundedRectangle(cornerRadius: 12)
                    .stroke(.primary.opacity(isPrimary ? 0.55 : 0.28), lineWidth: 1.2)
            }
        }
    }
}

struct QuickActionWidget: Widget {
    let kind = "KepingQuickActionWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: QuickActionProvider()) { _ in
            QuickActionWidgetView()
        }
        .configurationDisplayName("Aksi Cepat Keping")
        .description("Catat transaksi manual atau scan struk dalam 1 ketukan.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}
