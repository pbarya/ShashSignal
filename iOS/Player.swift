import SwiftUI
import AVKit

struct Channel: Decodable, Identifiable {
    let name: String
    let url: String
    let group: String
    let languages: String
    let section: String?
    let macPlaybackURL: String?
    var id: String { url }
    var isTV: Bool { group == "Live TV" }
}

@MainActor final class Playback: ObservableObject {
    @Published var current: Channel?
    @Published var player = AVPlayer()
    @Published var error: String?
    private var observation: NSKeyValueObservation?

    func play(_ channel: Channel) {
        player.pause()
        observation = nil
        current = channel
        error = nil
        guard let url = URL(string: channel.macPlaybackURL ?? channel.url) else {
            error = "Invalid stream address."
            return
        }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            self.error = "Audio output is unavailable."
        }
        let item = AVPlayerItem(url: url)
        player.replaceCurrentItem(with: item)
        observation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            guard item.status == .failed else { return }
            let reason = item.error?.localizedDescription ?? "Stream unavailable."
            Task { @MainActor in
                guard self?.player.currentItem === item else { return }
                self?.error = reason
            }
        }
        player.play()
    }

    func stop() {
        player.pause()
        observation = nil
        player.replaceCurrentItem(with: nil)
        current = nil
        error = nil
    }
}

@main struct ShashSignalBeta: App {
    var body: some Scene { WindowGroup { Library() } }
}

struct Library: View {
    @StateObject private var playback = Playback()
    @AppStorage("favourites") private var storedFavourites = "[]"
    @State private var filter = "All"
    @State private var query = ""
    let channels = ["television", "stations"].flatMap { name -> [Channel] in
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Channel].self, from: data)) ?? []
    }
    let filters = ["All", "Favourites", "Live TV", "UP & Uttarakhand", "Music TV", "Lucknow", "Delhi", "Kanpur", "Hindi", "Punjabi", "Haryanvi music", "News"]
    var favourites: Set<String> {
        (try? JSONDecoder().decode(Set<String>.self, from: Data(storedFavourites.utf8))) ?? []
    }
    var matching: [Channel] {
        channels.filter { channel in
            let categoryMatches = filter == "All" || filter == channel.group ||
                filter == channel.section || (filter == "Favourites" && favourites.contains(channel.id))
            return categoryMatches && (query.isEmpty ||
                "\(channel.name) \(channel.languages) \(channel.section ?? "")".localizedStandardContains(query))
        }
    }
    func toggleFavourite(_ channel: Channel) {
        var updated = favourites
        if !updated.insert(channel.id).inserted { updated.remove(channel.id) }
        if let data = try? JSONEncoder().encode(updated) {
            storedFavourites = String(decoding: data, as: UTF8.self)
        }
    }
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let current = playback.current {
                    if current.isTV {
                        VideoPlayer(player: playback.player).aspectRatio(16 / 9, contentMode: .fit)
                            .frame(maxHeight: 330).background(.black)
                    }
                    HStack {
                        VStack(alignment: .leading) {
                            Text(current.name).font(.headline)
                            if let error = playback.error { Text(error).font(.caption).foregroundStyle(.red) }
                        }
                        Spacer()
                        Button("Stop", systemImage: "stop.fill", action: playback.stop)
                    }.padding()
                }
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(filters, id: \.self) { name in
                            Button(name) { filter = name }
                                .buttonStyle(.borderedProminent)
                                .tint(filter == name ? .teal : .gray)
                        }
                    }.padding(.horizontal).padding(.vertical, 6)
                }
                List(matching) { channel in
                    HStack {
                        Button { playback.play(channel) } label: {
                            VStack(alignment: .leading) {
                                Text(channel.name).font(.headline)
                                Text(channel.section ?? channel.group).font(.caption).foregroundStyle(.secondary)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }.buttonStyle(.borderless)
                        Button { toggleFavourite(channel) } label: {
                            Image(systemName: favourites.contains(channel.id) ? "heart.fill" : "heart")
                        }.buttonStyle(.borderless).accessibilityLabel("Toggle favourite")
                    }
                }.searchable(text: $query, prompt: "Search channels and languages")
            }.navigationTitle("ShashSignal Beta")
        }
    }
}
