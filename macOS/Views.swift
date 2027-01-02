import SwiftUI
import AppKit
import AVKit
struct Broadcast: NSViewRepresentable {
 let player: AVPlayer
 func makeNSView(context:Context)->AVPlayerView {
  let view=AVPlayerView()
  view.controlsStyle = .none
  view.videoGravity = .resizeAspect
  view.player=player
  return view
 }
 func updateNSView(_ view:AVPlayerView,context:Context){
  if view.player !== player {view.player=player}
 }
}
struct WindowBridge: NSViewRepresentable {
 let attached: (NSWindow) -> Void
 func makeNSView(context: Context) -> NSView { NSView() }
 func updateNSView(_ view: NSView, context: Context) {
  DispatchQueue.main.async { if let window = view.window { attached(window) } }
 }
}
final class FullscreenControls: ObservableObject {
 @Published var visible = true
 var hovering = false
 var qualityOpen = false
 var hideTask: Task<Void, Never>?
 var scrollMonitor: Any?
 weak var window: NSWindow?
 var acceptedMouseMoves = false
}
final class PlayerWindow: ObservableObject {
 weak var window: NSWindow?
 @Published var fullScreen = false
}
final class QualityPopover: ObservableObject {
 @Published var open = false
}
struct QualityMenu: View {
 @ObservedObject var radio: Radio
 var onOpenChanged: (Bool) -> Void = { _ in }
 @StateObject private var popover = QualityPopover()
 private var qualityLabel: String {
  radio.playingHeight > 0 ? "Video quality, \(radio.playingHeight)p" : "Video quality"
 }
 private func option(_ title: String, height: Int) -> some View {
  Button {
   radio.selectQuality(height)
   popover.open = false
  } label: {
   HStack {
    Text(title)
    Spacer(minLength: 15)
    if radio.videoQuality == height { Image(systemName: "checkmark") }
   }.padding(.horizontal, 10).frame(height: 30).contentShape(Rectangle())
  }.buttonStyle(.plain)
 }
 var body: some View {
  Button { popover.open.toggle() } label: {
   Image(systemName: "gearshape.fill")
    .font(.system(size: 19, weight: .semibold))
    .foregroundStyle(.white)
    .frame(width: 38, height: 38)
    .background(.black.opacity(0.8), in: Circle())
    .contentShape(Circle())
  }
  .buttonStyle(.plain)
  .accessibilityLabel(qualityLabel)
  .help(qualityLabel)
  .onChange(of: popover.open) { open in onOpenChanged(open) }
  .popover(isPresented: $popover.open, arrowEdge: .trailing) {
   VStack(alignment: .leading, spacing: 4) {
    Text("Quality").font(.headline).padding(.horizontal, 10)
    if radio.playingHeight > 0 {
     Text("Playing at \(radio.playingHeight)p").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 10)
    }
    Divider()
    option("Auto", height: 0)
    ForEach(radio.availableQualities, id: \.self) { height in option("Up to \(height)p", height: height) }
    if radio.availableQualities.isEmpty {
     Text("Only Auto is available for this feed.").font(.caption).foregroundStyle(.secondary).padding(.horizontal, 10)
    }
   }.padding(12).frame(width: 200)
  }
 }
}
struct FullscreenTV: View {
 @ObservedObject var radio: Radio
 let close: () -> Void
 @StateObject private var controls = FullscreenControls()
 private var channels: [Station] { radio.list("Live TV") }
 private func reveal() {
  controls.hideTask?.cancel()
  withAnimation(.easeOut(duration: 0.18)) { controls.visible = true }
  controls.hideTask = Task { @MainActor in
   try? await Task.sleep(for: .seconds(4))
   guard !Task.isCancelled, !controls.hovering, !controls.qualityOpen else { return }
   withAnimation(.easeIn(duration: 0.2)) { controls.visible = false }
  }
 }
 private func step(_ direction: Int) {
  guard !channels.isEmpty else { return }
  let index = channels.firstIndex { $0.id == radio.current.id } ?? 0
  radio.play(channels[(index + direction + channels.count) % channels.count])
  reveal()
 }
 var body: some View {
  ZStack(alignment: .bottom) {
   Color.black
   WindowBridge { window in
    guard controls.window !== window else { return }
    controls.window = window
    controls.acceptedMouseMoves = window.acceptsMouseMovedEvents
    window.acceptsMouseMovedEvents = true
   }.allowsHitTesting(false)
   Broadcast(player: radio.player)
   if radio.status == "Connecting" || radio.status == "Buffering" { ProgressView().tint(.white) }
   VStack {
    HStack {
     Spacer()
     Button("Exit Full Screen", systemImage: "arrow.down.right.and.arrow.up.left", action: close).padding(9)
    }.foregroundStyle(.white).padding(12).background(.black.opacity(0.78))
    Spacer(minLength: 0)
    if !controls.visible {
     Button { reveal() } label: {
      Label("Show Channels", systemImage: "rectangle.grid.1x2")
       .font(.system(size: 16, weight: .semibold)).padding(12)
       .background(.black.opacity(0.85), in: Capsule())
     }.foregroundStyle(.white).padding(.bottom, 8)
     .onHover { if $0 { reveal() } }
    }
   }
   if controls.visible {
    VStack(spacing: 6) {
     QualityMenu(radio: radio) { open in
      controls.qualityOpen = open
      if !open { reveal() }
     }
     VStack(alignment: .leading, spacing: 12) {
     HStack(spacing: 16) {
      VStack(alignment: .leading, spacing: 3) {
       Text(radio.current.name).font(.headline)
       Text(radio.status).font(.caption).foregroundStyle(.secondary)
      }
      Spacer()
      Button("Previous", systemImage: "backward.end.fill") { step(-1) }
      Button(radio.active ? "Pause" : "Play", systemImage: radio.active ? "pause.fill" : "play.fill") { radio.toggle(); reveal() }
       .keyboardShortcut(.space, modifiers: [])
      Button("Hide Channels", systemImage: "chevron.down") { controls.hideTask?.cancel(); controls.hovering = false; controls.qualityOpen = false; controls.visible = false }
      Button("Next Channel", systemImage: "forward.end.fill") { step(1) }

     }
     ScrollViewReader { proxy in
      ScrollView(.horizontal) {
       HStack(spacing: 8) {
        ForEach(channels) { channel in
         Button {
          radio.play(channel)
          reveal()
         } label: {
          Text(channel.name)
           .font(.system(size: 18, weight: .semibold))
           .padding(.horizontal, 18).frame(minHeight: 46)
           .background(channel.id == radio.current.id ? Color.teal.opacity(0.75) : Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 9))
           .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.white.opacity(channel.id == radio.current.id ? 0.7 : 0.22)))
           .contentShape(Rectangle())
         }.id(channel.id)
        }
       }
      }.scrollIndicators(.visible)
       .onAppear { proxy.scrollTo(radio.current.id, anchor: .center) }
       .onChange(of: radio.current.id) { id in withAnimation { proxy.scrollTo(id, anchor: .center) } }
     }
    }
    .padding(20)
    .foregroundStyle(.white)
    .background(.black.opacity(0.86))
    }
    .onHover { inside in controls.hovering = inside; if !inside { reveal() } }
    .transition(.opacity)
   }
  }
  .buttonStyle(.plain)
  .focusable()
  .onExitCommand(perform: close)
  .ignoresSafeArea()
  .onAppear {
   reveal()
   controls.scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: [.scrollWheel, .mouseMoved, .keyDown]) { event in
    guard let window = controls.window, window.isKeyWindow,
          event.window == nil || event.window === window else { return event }
    if event.type == .keyDown {
     if event.keyCode == 53 { close(); return nil }
     if event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty {
      if event.keyCode == 124 { step(1); return nil }
      if event.keyCode == 123 { step(-1); return nil }
     }
    }
    if event.type == .scrollWheel { reveal() }
    if event.type == .mouseMoved,
       window.convertPoint(fromScreen: NSEvent.mouseLocation).y <= 40,
       !controls.visible { reveal() }
    return event
   }
  }
  .onDisappear {
   controls.hideTask?.cancel()
   if let monitor = controls.scrollMonitor { NSEvent.removeMonitor(monitor) }
   controls.scrollMonitor = nil
   controls.window?.acceptsMouseMovedEvents = controls.acceptedMouseMoves
   controls.window = nil
  }
 }
}
struct Skyline:View {
 var body:some View{
 Canvas { c,size in
 c.translateBy(x:size.width-370,y:size.height-190)
 func rect(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ col:Color){c.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(col))}
 func ball(_ x:Double,_ y:Double,_ r:Double,_ col:Color){c.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),with:.color(col))}
 func line(_ a:Double,_ b:Double,_ x:Double,_ y:Double,_ w:Double,_ col:Color){var p=Path();p.move(to:.init(x:a,y:b));p.addLine(to:.init(x:x,y:y));c.stroke(p,with:.color(col),lineWidth:w)}
 let gold=Color(red:1,green:0.79,blue:0.47),shadow=Color(red:0.025,green:0.18,blue:0.20)
 ball(221,111,84,gold)
 for i in 0..<8{rect(132,115+Double(i)*9,180,Double(i+1)*0.6,coral)}
 for i in 0..<26 {
 let x=Double(i)*15+10,y=Double(133+(i*37)%29)
 rect(x,y,16,80,ink.opacity(0.54))
 }
 func dome(_ x:Double,_ y:Double,_ r:Double){
 rect(x-r,y,2*r,190-y,shadow);ball(x,y,r,shadow)
 line(x,y-r-13,x,y-r,2,shadow);ball(x,y-r-6,2.5,shadow)
 rect(x-r-3,y,2*r+6,4,shadow)
 }
 dome(219,132,35)
 for x in [165.0,273.0,314.0] {
 dome(x,x==314 ? 73:92,8);rect(x-11,x==314 ? 76:95,22,4,shadow)
 for y in [113.0,132.0,152.0]{rect(x-10,y,20,3,shadow)}
 }
 dome(117,158,17);dome(342,146,22)
 rect(93,162,290,33,shadow)
 for x in stride(from:184.0,through:254.0,by:14){ball(x,154,4,gold);rect(x-4,154,8,11,gold)}
 for i in 0..<14 {rect(106+Double(i)*19,177,6,7,coral.opacity(0.65))}
 for (x,y) in [(131.0,53.0),(97,75),(160,38),(292,49)]{line(x-6,y-3,x,y,1.7,shadow);line(x,y,x+6,y-4,1.7,shadow)}
 for i in 1...3 {var p=Path();p.addArc(center:.init(x:314,y:49),radius:Double(i*7),startAngle:.degrees(-145),endAngle:.degrees(-35),clockwise:false);c.stroke(p,with:.color(gold),lineWidth:1.8)}
 }.allowsHitTesting(false)
 }
}
struct Library:View {
 @ObservedObject var r:Radio
 @FocusState var focus:Bool
 @StateObject private var display = PlayerWindow()
 private func toggleFullScreen() { display.window?.toggleFullScreen(nil) }
 var sidebar:some View {
 VStack(alignment:.leading,spacing:4){
 HStack(spacing:10){Image(systemName:"radio.fill").font(.system(size:24)).foregroundStyle(Color.orange);Text("ShashSignal").font(.system(size:21,weight:.bold,design:.rounded))}.padding(.leading,11).padding(.bottom,18)
 ForEach(categories.indices,id:\.self){i in
 let c=categories[i]
 if [0,3,6].contains(i){Text(i==0 ? "LIBRARY":i==3 ? "CITIES":"BROWSE").font(.system(size:10,weight:.bold)).tracking(1.6).opacity(0.55).padding(.top,10).padding(.leading,12).padding(.bottom,3)}
 Button {r.query="";r.category=c;r.expanded=false;focus=false} label:{
 HStack(spacing:9){Image(systemName:icons[i]).frame(width:18);Text(i==10 ? "Multilingual":i==11 ? "Radio News":c).font(.system(size:13,weight:.medium));Spacer();Text("\(r.list(c).count)").font(.caption.monospacedDigit()).opacity(0.68)}
 .padding(.horizontal,11).frame(height:30).background(r.category==c && r.query.isEmpty ? Color.white.opacity(0.16):.clear,in:RoundedRectangle(cornerRadius:8)).contentShape(Rectangle())
 }
 }
 Spacer(minLength:8)
 Menu {
 ForEach([15,30,45,60,90],id:\.self){n in Button("\(n) minutes"){r.sleepUntil=Date().addingTimeInterval(Double(n*60))}}
 if r.sleepUntil != nil{Button("Cancel timer"){r.sleepUntil=nil}}
 } label:{Label(r.sleepUntil.map{"Stop at "+$0.formatted(date:.omitted,time:.shortened)} ?? "Sleep timer",systemImage:"moon.stars")}.menuStyle(.borderlessButton).padding(.horizontal,10).colorScheme(.dark)
 }.padding(.horizontal,13).padding(.top,42).padding(.bottom,20).frame(width:218).foregroundStyle(.white).background(ink)
 }
 func heart(_ s:Station)->some View {
 let saved=r.favourites.contains(s.id)
 return Button{r.heart(s)}label:{Image(systemName:saved ? "heart.fill":"heart").font(.system(size:16)).foregroundStyle(saved ? coral:ink.opacity(0.52)).frame(width:32,height:32).contentShape(Rectangle())}.help(saved ? "Remove from favourites":"Save to favourites").accessibilityLabel(saved ? "Remove from favourites":"Save to favourites")
 }
 var hero:some View{
 ZStack(alignment:.leading){
 LinearGradient(colors:[Color(red:0.08,green:0.32,blue:0.33),Color(red:0.16,green:0.5,blue:0.48)],startPoint:.leading,endPoint:.trailing)
 Skyline()
 LinearGradient(colors:[ink.opacity(0.75),ink.opacity(0.5),.clear],startPoint:.leading,endPoint:UnitPoint(x:0.67,y:0))
 VStack(alignment:.leading,spacing:10){
 HStack{Circle().fill(r.active ? .green:Color.orange).frame(width:7,height:7);Text(r.status.uppercased()).tracking(1.5).font(.system(size:10,weight:.bold))}
 Text(r.current.name).font(.system(size:31,weight:.bold,design:.serif)).lineLimit(1).minimumScaleFactor(0.52)
 Text(r.current.detail).lineLimit(1).opacity(0.8)
 Button{r.toggle()}label:{Label(r.active ? "Pause":r.current.video ? "Watch live":"Listen live",systemImage:r.active ? "pause.fill":"play.fill").font(.system(size:13,weight:.bold)).padding(.horizontal,19).frame(height:34).background(Color(red:1,green:0.79,blue:0.47),in:Capsule()).foregroundStyle(ink)}.padding(.top,5)
 }.foregroundStyle(.white).padding(.leading,26).padding(.trailing,265)
 }.frame(height:184).clipShape(RoundedRectangle(cornerRadius:18))
 }
 func row(_ s:Station)->some View{
 let selected=s.id==r.current.id
 let accent=[ink,Color.indigo,Color.brown,Color.teal,Color.orange,Color.purple][s.name.utf8.reduce(0){$0+Int($1)}%6]
 return HStack(spacing:8){
 Button{if selected{r.toggle()}else{r.play(s)}}label:{
 HStack(spacing:13){
 Image(systemName:selected && r.active ? "speaker.wave.2.fill":s.symbol).font(.system(size:17)).foregroundStyle(accent).frame(width:37,height:37).background(accent.opacity(0.12),in:RoundedRectangle(cornerRadius:10))
 VStack(alignment:.leading,spacing:3){Text(s.name).font(.system(size:18,weight:.semibold));Text(s.detail).font(.caption).opacity(0.65)}.lineLimit(1)
 Spacer()
 Text(s.video ? (s.section ?? "Live TV"):s.group=="News" ? "Radio news":s.group=="Hindi and other languages" ? "Multilingual":s.group).font(.caption).opacity(0.68).lineLimit(1)
 Image(systemName:selected && r.active ? "pause.fill":"play.fill").font(.system(size:12)).padding(.horizontal,12)
 }.frame(height:56).contentShape(Rectangle())
 }
 heart(s)
 }.padding(.horizontal,10).background(selected ? Color.teal.opacity(0.09):.clear,in:RoundedRectangle(cornerRadius:10))
 }
 var content:some View{
 let items=r.visible
 return VStack(spacing:16){
 HStack{
 Text(r.query.isEmpty ? r.category:"Search results").font(.system(size:24,weight:.bold)).lineLimit(1).minimumScaleFactor(0.65)
 Spacer()
 HStack{Image(systemName:"magnifyingglass");TextField("Search all stations",text:$r.query).focused($focus).textFieldStyle(.plain)
 if !r.query.isEmpty{Button{r.query=""}label:{Image(systemName:"xmark.circle.fill")}}}.padding(.horizontal,12).frame(width:220,height:34).background(ink.opacity(0.06),in:Capsule())
 }
 if r.query.isEmpty {
 if r.current.video && r.active {
 ZStack(alignment:.topTrailing){
 Broadcast(player:r.player).frame(maxWidth:.infinity,maxHeight:.infinity).background(.black)
 if r.status != "Playing" {ProgressView().colorScheme(.dark).frame(maxWidth:.infinity,maxHeight:.infinity)}
 HStack {
 Button(action: toggleFullScreen) {
  Image(systemName: "arrow.up.left.and.arrow.down.right")
   .padding(10).foregroundStyle(.white).background(.black.opacity(0.7), in: Circle())
 }.padding(10).help("Enter Full Screen").accessibilityLabel("Enter Full Screen")
 }.foregroundStyle(.white).background(.black.opacity(0.75), in: RoundedRectangle(cornerRadius: 10)).padding(8)
 }.frame(height:r.expanded ? nil:280).clipShape(RoundedRectangle(cornerRadius:14))
 .overlay(alignment: .trailing) { QualityMenu(radio: r).padding(.trailing, 12) }
 } else if ["News","Live TV"].contains(r.category) && r.current.group != r.category {
 HStack{Image(systemName:"tv").font(.title);Text(r.category=="Live TV" ? "News, regional channels and music":"Radio news").font(.headline);Spacer();Text("LIVE").font(.caption.bold()).padding(7).background(coral,in:Capsule())}.padding(18).foregroundStyle(.white).background(ink,in:RoundedRectangle(cornerRadius:13))
 } else {hero}
 }
 if !(r.expanded && r.active && r.current.video && r.query.isEmpty) {
 if r.category=="Live TV" && r.query.isEmpty {
 HStack(spacing:6){
 ForEach(r.tvSections,id:\.self){part in
 let count=r.list("Live TV").filter{part=="All TV" || $0.section==part}.count
 Button{r.tvSection=part}label:{
 HStack(spacing:6){Text(part).fontWeight(.semibold);Text(String(count)).monospacedDigit().opacity(0.75)}
 .font(.system(size:12)).lineLimit(1).padding(.horizontal,12).frame(height:30)
 .foregroundStyle(r.tvSection==part ? .white:ink)
 .background(r.tvSection==part ? ink:ink.opacity(0.07),in:Capsule())
 }
 }
 Spacer(minLength:0)
 }
 }
 HStack{Text(["News","Live TV"].contains(r.category) ? "CHANNELS":"STATIONS").tracking(1.4).font(.system(size:11,weight:.bold));Text("\(items.count)").font(.caption.bold()).padding(.horizontal,7).padding(.vertical,2).background(ink.opacity(0.08),in:Capsule());Spacer()}.padding(.top,3)
 if items.isEmpty{
 VStack(spacing: 12) {
  Image(systemName: r.query.isEmpty ? "heart" : "magnifyingglass").font(.largeTitle)
  Text(r.query.isEmpty ? "No favourites yet" : "No matching stations").font(.title2.bold())
  Text(r.query.isEmpty ? "Click a heart beside a station to save it here." : "Try a different station, city or language.").foregroundStyle(.secondary)
 }.frame(maxWidth: .infinity, maxHeight: .infinity)
 }else{
 ScrollView{LazyVStack(spacing:1){ForEach(items){s in row(s);Divider().opacity(0.5)}}}.id(r.category+r.query+r.tvSection).scrollIndicators(.automatic)
 }
 }
 }.padding(.horizontal,26).padding(.top,32).frame(maxWidth:.infinity,maxHeight:.infinity).background(paper)
 }
 var bar:some View{
 HStack(spacing:16){
 VStack(alignment:.leading,spacing:4){Text(r.current.name).bold().lineLimit(1);Text(r.status).font(.caption).opacity(0.7)}.frame(maxWidth:.infinity,alignment:.leading)
 heart(r.current)
 HStack(spacing:22){
 Button{r.step(-1)}label:{Image(systemName:"backward.end.fill")}.help("Previous station")
 Button{r.toggle()}label:{Image(systemName:r.active ? "pause.fill":"play.fill").foregroundStyle(.white).frame(width:44,height:44).background(ink,in:Circle())}.keyboardShortcut(.space,modifiers:[]).help("Play or pause")
 Button{r.step(1)}label:{Image(systemName:"forward.end.fill")}.help("Next station")
 }.font(.system(size:17))
 HStack{Spacer();Image(systemName:r.volume==0 ? "speaker.slash.fill":"speaker.wave.2.fill");Slider(value:$r.volume,in:0...1).frame(width:122).tint(ink).accessibilityLabel("Volume")}.frame(maxWidth:.infinity)
 }.padding(.horizontal,26).frame(height:76).background(.white)
 }
 var body:some View{
 Group {
  if display.fullScreen && r.current.video {
   FullscreenTV(radio: r, close: toggleFullScreen)
  } else {
   VStack(spacing:0){HStack(spacing:0){sidebar;content};Divider();bar}
    .foregroundStyle(ink)
  }
 }
 .background(WindowBridge { candidate in if display.window !== candidate { display.window = candidate } })
 .onReceive(NotificationCenter.default.publisher(for: NSWindow.didEnterFullScreenNotification)) { note in
  if note.object as? NSWindow === display.window { display.fullScreen = true }
 }
 .onReceive(NotificationCenter.default.publisher(for: NSWindow.didExitFullScreenNotification)) { note in
  if note.object as? NSWindow === display.window { display.fullScreen = false }
 }
 .foregroundStyle(ink).buttonStyle(.plain).preferredColorScheme(.light)
 .frame(minWidth:920,minHeight:690).ignoresSafeArea(.container,edges:.top)
 .background(Button(""){focus=true}.keyboardShortcut("f").hidden())
 .onExitCommand {r.expanded=false;r.query=""}
 .task{if testing {await r.check()}}
 }
}
@main struct PTRadio:App{
 @StateObject var radio=Radio()
 var body:some Scene{
 Window("ShashSignal Beta",id:"player"){Library(r:radio)}
 .windowStyle(.hiddenTitleBar).defaultSize(width:1040,height:760)
 .commands{CommandMenu("Playback"){
 Button("Play / Pause"){radio.toggle()}.keyboardShortcut("p",modifiers:[.command,.shift])
 Button("Next Station"){radio.step(1)}.keyboardShortcut(.rightArrow,modifiers:.command)
 Button("Previous Station"){radio.step(-1)}.keyboardShortcut(.leftArrow,modifiers:.command)
 Button("Toggle Favourite"){radio.heart(radio.current)}.keyboardShortcut("d")
 }}
 }
}
