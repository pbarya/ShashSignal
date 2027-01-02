import SwiftUI
import AVKit
import UIKit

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
    @Published var qualityOptions: [Int] = []
    @Published var playingHeight = 0
    @Published var quality = UserDefaults.standard.integer(forKey: "videoQuality")
    private var qualityRequest: Task<Void, Never>?
    private var sizeObservation: NSKeyValueObservation?
    private var channelOfferingQuality: String?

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
        playingHeight = 0
        if channel.isTV {
            if quality > 0 {
                item.preferredMaximumResolution = CGSize(width: CGFloat(quality) * 16 / 9, height: CGFloat(quality))
            }
            if channelOfferingQuality != channel.id { loadQualities(url, channelID: channel.id) }
        } else {
            qualityRequest?.cancel()
            channelOfferingQuality = nil
            qualityOptions = []
        }
        sizeObservation = item.observe(\.presentationSize, options: [.initial, .new]) { [weak self] item, _ in
            let height = Int(item.presentationSize.height)
            Task { @MainActor in
                guard self?.player.currentItem === item else { return }
                self?.playingHeight = height
            }
        }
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

    func selectQuality(_ height: Int) {
        guard let channel = current, channel.isTV, height != quality else { return }
        quality = height
        UserDefaults.standard.set(height, forKey: "videoQuality")
        play(channel)
    }

    private func loadQualities(_ url: URL, channelID: String) {
        qualityRequest?.cancel()
        qualityOptions = []
        channelOfferingQuality = channelID
        qualityRequest = Task { [weak self] in
            var request = URLRequest(url: url, timeoutInterval: 8)
            request.setValue("application/vnd.apple.mpegurl, */*", forHTTPHeaderField: "Accept")
            guard let (data, response) = try? await URLSession.shared.data(for: request),
                  let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                  data.count <= 262_144,
                  let playlist = String(data: data, encoding: .utf8),
                  playlist.hasPrefix("#EXTM3U"), !Task.isCancelled,
                  self?.current?.id == channelID else { return }
            let heights = playlist.split(whereSeparator: \.isNewline).compactMap { line -> Int? in
                guard line.hasPrefix("#EXT-X-STREAM-INF:"),
                      let resolution = line.components(separatedBy: "RESOLUTION=").dropFirst().first?
                        .split(separator: ",").first else { return nil }
                return resolution.split(separator: "x").last.flatMap { Int($0) }
            }
            self?.qualityOptions = Set(heights).sorted(by: >)
        }
    }

    func stop() {
        player.pause()
        observation = nil
        player.replaceCurrentItem(with: nil)
        current = nil
        error = nil
        sizeObservation = nil
        qualityRequest?.cancel()
        channelOfferingQuality = nil
        qualityOptions = []
        playingHeight = 0
    }
}

private final class PlayerSurface: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

private struct StreamPicture: UIViewRepresentable {
    let player: AVPlayer
    func makeUIView(context: Context) -> PlayerSurface {
        let view = PlayerSurface()
        view.backgroundColor = .black
        view.playerLayer.videoGravity = .resizeAspect
        view.playerLayer.player = player
        return view
    }
    func updateUIView(_ view: PlayerSurface, context: Context) {
        if view.playerLayer.player !== player { view.playerLayer.player = player }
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
    @State private var manualFullScreen = false
    @State private var dismissedLandscape = false
    @State private var wasLandscape = false
    let channels = ["television", "stations"].flatMap { name -> [Channel] in
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        return (try? JSONDecoder().decode([Channel].self, from: data)) ?? []
    }
    let filters = ["All", "Radio", "Live TV", "Favourites", "UP & Uttarakhand", "Music TV", "Lucknow", "Delhi", "Kanpur", "Hindi", "Punjabi", "Haryanvi music", "News"]
    var favourites: Set<String> {
        (try? JSONDecoder().decode(Set<String>.self, from: Data(storedFavourites.utf8))) ?? []
    }
    var matching: [Channel] {
        channels.filter { channel in
            let categoryMatches = filter == "All" || filter == channel.group ||
                filter == channel.section || (filter == "Radio" && !channel.isTV) || (filter == "Favourites" && favourites.contains(channel.id))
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
    private var qualityMenu: some View {
        Menu {
            if playback.playingHeight > 0 {
                Text("Playing at \(playback.playingHeight)p")
            }
            Button { playback.selectQuality(0) } label: {
                if playback.quality == 0 { Label("Auto", systemImage: "checkmark") }
                else { Text("Auto") }
            }
            ForEach(playback.qualityOptions, id: \.self) { height in
                Button { playback.selectQuality(height) } label: {
                    if playback.quality == height { Label("Up to \(height)p", systemImage: "checkmark") }
                    else { Text("Up to \(height)p") }
                }
            }
        } label: {
            Image(systemName: "gearshape.fill").font(.title3)
                .frame(width: 44, height: 44).background(.black.opacity(0.7), in: Circle())
        }
        .accessibilityLabel("Video quality")
    }

    private func videoControls(isFullScreen: Bool, onToggle: @escaping () -> Void) -> some View {
        HStack(spacing: 10) {
            Spacer()
            qualityMenu
            Button(action: onToggle) {
                Image(systemName: isFullScreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                    .font(.title3).frame(width: 44, height: 44)
                    .background(.black.opacity(0.7), in: Circle())
            }
            .accessibilityLabel(isFullScreen ? "Exit full screen" : "Enter full screen")
        }.foregroundStyle(.white).padding(8)
    }

    private var library: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let current = playback.current {
                    if current.isTV {
                        StreamPicture(player: playback.player)
                            .frame(maxWidth: .infinity)
                            .aspectRatio(16.0 / 9, contentMode: .fit)
                            .frame(maxHeight: 330)
                            .overlay(alignment: .bottomTrailing) {
                                videoControls(isFullScreen: false) { manualFullScreen = true }
                            }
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
                                .accessibilityAddTraits(filter == name ? .isSelected : [])
                        }
                    }.padding(.horizontal).padding(.vertical, 6)
                }
                List(matching) { channel in
                    HStack {
                        Button {
                            dismissedLandscape = false
                            playback.play(channel)
                        } label: {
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

    var body: some View {
        GeometryReader { geometry in
            let landscape = geometry.size.width > geometry.size.height
            let expanded = playback.current?.isTV == true &&
                (manualFullScreen || (landscape && !dismissedLandscape))
            ZStack {
                library
                    .opacity(expanded ? 0 : 1)
                    .allowsHitTesting(!expanded)
                    .accessibilityHidden(expanded)
                if expanded {
                    ZStack {
                        StreamPicture(player: playback.player).ignoresSafeArea()
                        if let error = playback.error {
                            Text(error).foregroundStyle(.white).padding().background(.black.opacity(0.8), in: Capsule())
                        }
                    }
                    .overlay(alignment: .bottomTrailing) {
                        videoControls(isFullScreen: true) {
                            manualFullScreen = false
                            dismissedLandscape = landscape
                        }
                    }
                }
            }
            .onChange(of: landscape) { _, value in
                if wasLandscape && !value { manualFullScreen = false }
                dismissedLandscape = false
                wasLandscape = value
            }
            .onChange(of: playback.current?.isTV) { _, isTV in
                if isTV != true { manualFullScreen = false }
            }
        }
    }
}
