import SwiftUI
import AVFoundation

/// A still or photo in a frame: cropped to the frame's ratio around its focus
/// point (like CSS object-position), with a slow push-in once it loads.
struct Framed<Credit: View>: View {
    let url: URL
    let aspect: Double
    let imageSize: CGSize
    let focus: UnitPointValue
    var tag: String?
    @ViewBuilder var credit: Credit

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var push = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { g in
                let scale = max(g.size.width / imageSize.width, g.size.height / imageSize.height)
                let w = imageSize.width * scale
                let h = imageSize.height * scale
                AsyncImage(url: url, transaction: Transaction(animation: .easeOut(duration: 0.8))) { phase in
                    if let image = phase.image {
                        image
                            .resizable()
                            .frame(width: w, height: h)
                            .offset(x: (g.size.width - w) * focus.x, y: (g.size.height - h) * focus.y)
                            .frame(width: g.size.width, height: g.size.height, alignment: .topLeading)
                            .scaleEffect(push ? 1.06 : 1, anchor: UnitPoint(x: focus.x, y: focus.y))
                            .transition(.opacity)
                            .onAppear {
                                guard !reduceMotion else { return }
                                withAnimation(.linear(duration: 24)) { push = true }
                            }
                    } else {
                        Theme.paperRaised
                    }
                }
            }
            .aspectRatio(aspect, contentMode: .fit)
            .clipped()
            .overlay(alignment: .topTrailing) {
                if let tag {
                    Text(tag)
                        .font(.mono(10, bold: true))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Theme.paper.opacity(0.7))
                        .padding(8)
                }
            }
            credit
                .font(.mono(10, relativeTo: .caption2))
                .foregroundStyle(Theme.inkMute)
        }
    }
}

/// "Caption. Photo: Author, CC BY 2.0, via Wikimedia Commons", with links.
struct PhotoCredit: View {
    let photo: Photo

    var body: some View {
        var s = AttributedString("\(photo.caption). ")
        var author = AttributedString("Photo: \(photo.author)")
        author.link = URL(string: photo.source)
        var license = AttributedString(photo.license)
        license.link = photo.licenseUrl.flatMap(URL.init(string:))
        s += author + AttributedString(", ") + license + AttributedString(", via Wikimedia Commons")
        return Text(s).tint(Theme.inkMute)
    }
}

/// The board for sport and music: a heading, the big line, a footer.
struct Scoreboard: View {
    let board: Moment.Board
    let color: Color

    var body: some View {
        VStack(spacing: 10) {
            Text(board.top.uppercased())
                .font(.mono(12, bold: true, relativeTo: .caption))
                .tracking(2)
                .foregroundStyle(color)
            Text(board.score.uppercased())
                .font(.mono(34, bold: true, relativeTo: .largeTitle))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.6)
            Text(board.bottom)
                .font(.mono(12, relativeTo: .caption))
                .foregroundStyle(Theme.inkMute)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 16)
        .background(Theme.paperRaised, in: .rect(cornerRadius: 4))
        .overlay(alignment: .top) { color.frame(height: 3) }
        .clipShape(.rect(cornerRadius: 4))
    }
}

/// A 30-second preview with its album cover. Apple previews play directly;
/// Deezer's links expire, so a fresh one comes through our site.
struct SongRow: View {
    let song: Song

    @State private var player: AVPlayer?
    @State private var playing = false
    @State private var loading = false

    var body: some View {
        HStack(spacing: 14) {
            ZStack(alignment: .bottomTrailing) {
                AsyncImage(url: song.art.flatMap(URL.init(string:))) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    Theme.paperRaised
                }
                .frame(width: 88, height: 88)
                .clipShape(.rect(cornerRadius: 3))

                Button(action: toggle) {
                    Image(systemName: playing ? "pause.fill" : "play.fill")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(Theme.paper)
                        .frame(width: 38, height: 38)
                        .background(Theme.ink, in: .circle)
                        .contentTransition(.symbolEffect(.replace))
                }
                .offset(x: 10, y: 10)
                .disabled(loading)
                .accessibilityLabel(playing ? "Pause preview" : "Play preview")
                .sensoryFeedback(.selection, trigger: playing)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(song.title).font(.mono(15, bold: true))
                Text(song.artist).font(.mono(13)).foregroundStyle(Theme.inkMute)
                if let album = song.album {
                    Text([album, song.year].compactMap { $0 }.joined(separator: ", "))
                        .font(.mono(11))
                        .foregroundStyle(Theme.inkMute)
                }
                Text(song.deezer != nil ? "Preview from Deezer" : "Preview from Apple Music")
                    .font(.mono(10))
                    .foregroundStyle(Theme.inkMute.opacity(0.7))
            }
            Spacer(minLength: 0)
        }
        .padding(.trailing, 4)
        .onDisappear { player?.pause() }
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.didPlayToEndTimeNotification)) { note in
            if (note.object as? AVPlayerItem) === player?.currentItem { playing = false; player?.seek(to: .zero) }
        }
    }

    private func toggle() {
        if playing {
            player?.pause()
            playing = false
            return
        }
        if let player {
            player.play()
            playing = true
            return
        }
        loading = true
        Task {
            defer { loading = false }
            guard let url = await previewURL() else { return }
            try? AVAudioSession.sharedInstance().setCategory(.playback)
            let p = AVPlayer(url: url)
            player = p
            p.play()
            playing = true
        }
    }

    private func previewURL() async -> URL? {
        if let id = song.deezer {
            struct Track: Decodable { let preview: String }
            let url = ContentStore.site.appending(path: "deezer/track/\(id)")
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  let track = try? JSONDecoder().decode(Track.self, from: data) else { return nil }
            return URL(string: track.preview)
        }
        return song.preview.flatMap(URL.init(string:))
    }
}
