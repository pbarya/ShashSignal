import SwiftUI
import AVFoundation
import AppKit

struct Station: Decodable,Identifiable {
 let name,url,group,languages,region:String
 let section:String?
 let macPlaybackURL:String?
 var video:Bool {group=="Live TV"}
 var id:String {url}
 var detail:String { languages.split(separator:",").map{$0.trimmingCharacters(in:.whitespaces).capitalized}.joined(separator:" · ") }
 var symbol:String {
 switch group {
 case "Live TV":return section=="Music TV" ? "music.tv.fill":"tv.fill"
 case "News":return "newspaper.fill"
 case "Haryanvi music","Punjabi":return "music.note.list"
 case "Delhi":return "building.columns.fill"
 case "Lucknow":return "radio.fill"
 case "Kanpur":return "antenna.radiowaves.left.and.right"
 default:return "waveform"
 }
 }
}
let defaults=UserDefaults.standard
let quick="Quick Picks", fav="Favourites", all="All Stations"
let categories=[quick,fav,all,"Lucknow","Delhi","Kanpur","Hindi","Punjabi","Haryanvi music","Haryana regional","Hindi and other languages","News","Live TV"]
let icons=["sparkles","heart","square.grid.2x2","mappin.and.ellipse","mappin.and.ellipse","mappin.and.ellipse","music.note","music.note","guitars","radio","globe","newspaper","tv"]
let ink=Color(red:0.055,green:0.20,blue:0.205), coral=Color(red:0.98,green:0.38,blue:0.19),paper=Color(red:0.988,green:0.977,blue:0.95)
let testing=CommandLine.arguments.contains("--check")
@MainActor final class Radio:ObservableObject {
 let stations:[Station], picks:Set<String>
 @Published var tvSection="All TV"
 let tvSections=["All TV","National news","UP & Uttarakhand","Music TV"]
 @Published var current:Station
 @Published var category=quick; @Published var query=""; @Published var status="Ready"; @Published var sleepUntil:Date?
 @Published var favourites=Set(defaults.stringArray(forKey:"hearts") ?? []) {
 didSet {if !testing {defaults.set(Array(favourites),forKey:"hearts")}}
 }
 @Published var volume=defaults.object(forKey:"volume") as? Double ?? 0.55 {
 didSet {player.volume=Float(volume);if !testing {defaults.set(volume,forKey:"volume")}}
 }
 @Published var player=AVPlayer()
 @Published var expanded=false
 @Published var videoQuality = defaults.integer(forKey: "videoQuality")
 @Published var availableQualities: [Int] = []
 @Published var playingHeight = 0
 private var qualityStation: String?
 private var qualityRequest: Task<Void, Never>?
 private func applyQuality(to item: AVPlayerItem) {
  item.preferredMaximumResolution = videoQuality == 0
   ? .zero : CGSize(width: CGFloat(videoQuality) * 16 / 9, height: CGFloat(videoQuality))
 }
 func selectQuality(_ height: Int) {
  videoQuality = height
  defaults.set(height, forKey: "videoQuality")
  if current.video, let item = player.currentItem {
   applyQuality(to: item)
   play(current, keep: true)
  }
 }
 private func loadQualities(_ url: URL) {
  qualityRequest?.cancel()
  availableQualities = []
  qualityRequest = Task { [weak self] in
   var request = URLRequest(url: url, timeoutInterval: 8)
   request.setValue("application/vnd.apple.mpegurl, */*", forHTTPHeaderField: "Accept")
   guard let (data, _) = try? await URLSession.shared.data(for: request),
         !Task.isCancelled, let playlist = String(data: data, encoding: .utf8),
         playlist.hasPrefix("#EXTM3U") else { return }
   let pattern = #"(?:^|[:,])RESOLUTION=[0-9]+x([0-9]+)"#
   let regex = try! NSRegularExpression(pattern: pattern, options: [.anchorsMatchLines])
   let heights = regex.matches(in: playlist, range: NSRange(playlist.startIndex..., in: playlist))
    .compactMap { match in Range(match.range(at: 1), in: playlist).flatMap { Int(playlist[$0]) } }
   self?.availableQualities = Set(heights).sorted(by: >)
  }
 }
 var monitor:Timer?
 var started=Date(), lastSound=Date()
 var active:Bool {status=="Playing" || status=="Connecting" || status=="Buffering"}
 var queue=[Station]()
 init(){
 let b=Bundle.main
 let television=try! JSONDecoder().decode([Station].self,from:Data(contentsOf:b.url(forResource:"television",withExtension:"json")!))
 stations=try! television + JSONDecoder().decode([Station].self,from:Data(contentsOf:b.url(forResource:"stations",withExtension:"json")!))
 picks=Set(try! String(contentsOf:b.url(forResource:"picks",withExtension:"m3u")!,encoding:.utf8).components(separatedBy:.newlines))
 let last=defaults.string(forKey:"last") ?? ""
 current=stations.first{$0.url==last} ?? stations.first{$0.name=="FM Rainbow Lucknow"} ?? stations[0]
 if CommandLine.arguments.contains("--live-tv"){category="Live TV"}
 if CommandLine.arguments.contains("--resume") && !testing {play(current);queue=list(current.group)}
 monitor=Timer.scheduledTimer(withTimeInterval:0.5,repeats:true){[weak self] _ in Task{@MainActor in self?.tick()}}
 }
 func list(_ c:String)->[Station]{
 if c==all{return stations}

 if c==fav{return stations.filter{favourites.contains($0.id)}}
 if c==quick{return stations.filter{picks.contains($0.id)}}
 return stations.filter{$0.group==c}
 }
 var visible:[Station]{
 let q=query.trimmingCharacters(in:.whitespacesAndNewlines)
 if q.isEmpty && category=="Live TV" && tvSection != "All TV" {return list(category).filter{$0.section==tvSection}}
 if q.isEmpty{return list(category)}
 return stations.filter{[$0.name,$0.group,$0.languages,$0.region,$0.section ?? ""].joined(separator:" ").localizedStandardContains(q)}
 }
 func heart(_ s:Station){if !favourites.insert(s.id).inserted{favourites.remove(s.id)}}
 func stop(_ text:String="Paused"){player.pause();player.replaceCurrentItem(with:nil);status=text;expanded=false;playingHeight=0}
 func play(_ s:Station, keep:Bool=false){
 if !keep {queue=visible.contains(where:{$0.id==s.id}) ? visible : list(s.group)}
 stop();current=s
 if !s.video {expanded=false}
 if s.video && !query.isEmpty {query="";category="Live TV";tvSection=s.section ?? "All TV"}
 guard let u=URL(string:s.macPlaybackURL ?? s.url) else{status="Unavailable";return}
 if !testing { defaults.set(s.url,forKey:"last") }
 let item=AVPlayerItem(url:u);item.preferredForwardBufferDuration=3
 if s.video {
  applyQuality(to: item)
  if availableQualities.isEmpty || qualityStation != s.id {
   qualityStation = s.id
   loadQualities(u)
  }
 }
 player=AVPlayer(playerItem:item);player.volume=Float(volume);player.isMuted=testing
 player.allowsExternalPlayback=false
 started=Date();lastSound=started;status="Connecting";player.play()
 }
 func toggle(){if active{stop()}else{play(current)}}
 func step(_ n:Int){
 if queue.isEmpty{queue=list(quick)}
 guard !queue.isEmpty else{return}
 let i=queue.firstIndex{$0.id==current.id} ?? (n>0 ? -1 : 0)
 play(queue[(i+n+queue.count)%queue.count],keep:true)
 }
 func tick(){
 if let t=sleepUntil,Date()>=t {sleepUntil=nil;stop();return}
 guard active else{return}
 let height = Int(player.currentItem?.presentationSize.height ?? 0)
 if height != playingHeight { playingHeight = height }
 if player.currentItem?.status == .failed || Date().timeIntervalSince(lastSound)>24 {stop("Unavailable · retry");return}
 if player.timeControlStatus == .playing {lastSound=Date();if status != "Playing"{status="Playing"}}
 else if status=="Playing"{status="Buffering"}
 }
 func check() async {
 category="Kanpur";precondition(visible.count==2);query="Rainbow Lucknow";precondition(visible.count==1)
 let s=visible[0];let old=favourites;heart(s);precondition(old != favourites);heart(s);precondition(old==favourites)
 query="";category=quick;precondition(visible.count==27);precondition(list("Live TV").count>8);category="Live TV";for g in tvSections {tvSection=g;precondition(!visible.isEmpty);print(g,visible.count)};tvSection="All TV";precondition(list("News").count==3)
 print("Search, categories and favourites OK")
 for name in CommandLine.arguments.dropFirst(2){
 guard let s=stations.first(where:{$0.name==name}) else{print("Missing",name);continue}
 play(s)
 var first:Double?
 for _ in 0..<48 {
 try? await Task.sleep(nanoseconds:500000000)
 if player.timeControlStatus == .playing {let t=player.currentTime().seconds;if first == nil {first=t}; if t-(first ?? t)>2.5 {break}}
 if player.currentItem?.status == .failed {break}
 }
 print(name,status,player.currentTime().seconds,player.currentItem?.error?.localizedDescription ?? "");fflush(stdout);stop()
 }
 exit(0)
 }
}
