import SwiftUI
import WidgetKit
import AppIntents

private struct Entry: TimelineEntry {
    let date = Date()
}

private struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry { Entry() }
    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry()) }
    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        completion(Timeline(entries: [Entry()], policy: .never))
    }
}

private struct NewTweetView: View {
    @Environment(\.widgetFamily) private var family
    private let blue = Color(red: 0.11, green: 0.61, blue: 0.94)
    private func destination(_ action: TweetAction) -> URL {
        URL(string: "espeluncatwitter://compose/widget/" + action.rawValue)!
    }

    @ViewBuilder private var content: some View {
        if family == .accessoryCircular {
            Image(systemName: "square.and.pencil").font(.title).accessibilityLabel("Novo Tweet")
        } else {
            HStack {
                VStack(alignment: .leading, spacing: 10) {
                    Image("TwitterBird").resizable().scaledToFit().frame(width: 38, height: 34)
                    Spacer(minLength: 0)
                    Text("Novo Tweet").font(.headline).minimumScaleFactor(0.7).lineLimit(1)
                    Link(destination: destination(.write)) {
                        Label("Escrever", systemImage: "square.and.pencil")
                            .font(.caption.bold()).foregroundStyle(.white)
                            .padding(.horizontal, 12).padding(.vertical, 7).background(blue, in: Capsule())
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
                if family == .systemMedium {
                    Divider()
                    VStack(alignment: .leading, spacing: 12) {
                        Link(destination: destination(.media)) { Label("Com mídia", systemImage: "photo") }
                        Link(destination: destination(.resume)) { Label("Rascunho", systemImage: "doc.text") }
                        Link(destination: destination(.review)) { Label("Revisar", systemImage: "pencil") }
                    }.font(.subheadline.weight(.medium)).tint(blue)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    var body: some View {
        if #available(iOS 17, *) {
            content.widgetURL(destination(.write)).containerBackground(.background, for: .widget)
        } else {
            content.widgetURL(destination(.write))
        }
    }
}

private struct NewTweetWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "social.espelunca.twitter.new", provider: Provider()) { _ in NewTweetView() }
            .configurationDisplayName("Novo Tweet")
            .description("Escreva um tweet sem passar pela timeline.")
            .supportedFamilies([.systemSmall,.systemMedium,.accessoryCircular])
    }
}

@available(iOS 18.0, *)
private struct NewTweetControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "social.espelunca.twitter.control") {
            ControlWidgetButton(action: OpenTweetControl(target: .write)) {
                Label("Novo Tweet", systemImage: "square.and.pencil")
            }
        }
        .displayName("Novo Tweet")
        .description("Abrir o compositor rápido.")
    }
}

@main
struct TwitterWidgets: WidgetBundle {
    var body: some Widget {
        NewTweetWidget()
        if #available(iOS 18.0, *) { NewTweetControl() }
    }
}
