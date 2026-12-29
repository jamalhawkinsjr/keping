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

    private let scanURL = URL(string: "financetracker://scan-screenshot")!
    private let addURL = URL(string: "financetracker://add-transaction")!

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
                    Text("Keping")
                        .font(.headline)
                    Text("Scan Struk Cepat")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .widgetURL(scanURL)

        default:
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Image("KepingLogo")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 20, height: 20)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                    Text("keping")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer()
                }

                Link(destination: scanURL) {
                    Label("Scan Struk", systemImage: "doc.viewfinder")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 10)
                        .background(Color(red: 0.06, green: 0.46, blue: 0.43), in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(.white)
                }

                Link(destination: addURL) {
                    Label("Input Manual", systemImage: "plus")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.vertical, 8)
                        .padding(.horizontal, 10)
                        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(.primary)
                }
            }
            .containerBackground(.fill.tertiary, for: .widget)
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
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular])
    }
}
