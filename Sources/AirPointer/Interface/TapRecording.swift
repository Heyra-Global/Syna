import AppKit

// Tap recording: a guided script of cued front and back taps, a change of grip, double taps and stretches of handling
// with no taps, saved with the raw motion the tap detectors saw. Every recording has a known answer, so it can be replayed
// through any version of the detectors (`--replay-taps`) and scored on misses, wrong-side taps, extra taps and false taps.
struct TapRecordingScript:Codable,Equatable {
    enum Side:String,Codable{case front,back}
    // A cue asks for `taps` taps on one side. Taps from `from` up to `until` (seconds from the start) answer it.
    struct Cue:Codable,Equatable{var at:Double;var until:Double;var side:Side;var taps:Int}
    struct Stretch:Codable,Equatable{var name:String;var title:String;var instruction:String;var from:Double;var to:Double;var cues:[Cue]}
    var stretches:[Stretch]
    var end:Double{stretches.last?.to ?? 0}
    // Time to read a new instruction, and how early a tap may land ahead of its cue.
    static let ready=4.0,early=0.3,cueEvery=2.0,mixedEvery=2.5,doubleEvery=3.0,quietFor=30.0

    static func standard(seed:UInt64)->TapRecordingScript {
        var random=SplitMix(seed),t=0.0,stretches:[Stretch]=[]
        func add(_ name:String,_ title:String,_ instruction:String,ready:Double=Self.ready,every:Double=0,sides:[Side]=[],taps:Int=1,quiet:Double=0) {
            let from=t,first=t+ready
            let cues=sides.enumerated().map{Cue(at:first+Double($0.offset)*every,until:first+Double($0.offset+1)*every-Self.early,side:$0.element,taps:taps)}
            t=first+Double(sides.count)*every+quiet
            stretches.append(Stretch(name:name,title:title,instruction:instruction,from:from,to:t,cues:cues))
        }
        func mixed(_ count:Int)->[Side]{
            var sides=Array(repeating:Side.front,count:count/2)+Array(repeating:Side.back,count:count-count/2)
            for k in stride(from:sides.count-1,to:0,by:-1){sides.swapAt(k,Int(random.next()%UInt64(k+1)))}
            return sides
        }
        add("front","Tap the front","Hold the case the way you normally do. Tap the front once on each cue.",every:cueEvery,sides:Array(repeating:.front,count:12))
        add("back","Tap the back","Same grip. Tap the back once on each cue.",every:cueEvery,sides:Array(repeating:.back,count:12))
        add("mixed","Front or back","Tap the side each cue shows, once.",every:mixedEvery,sides:mixed(16))
        add("regrip","Change your grip","Hold the case differently: the other hand, or looser, or turned a little. Keep that grip and tap the side each cue shows.",ready:6,every:mixedEvery,sides:mixed(10))
        add("doubles","Tap twice","Tap the side each cue shows twice, quickly, the way you would for a double tap.",every:doubleEvery,sides:[.front,.back,.front,.back,.front,.back],taps:2)
        add("handling","Don’t tap: handle it","Pick the case up, put it down, turn it over, slip it into a pocket and out again. Don’t tap it.",quiet:quietFor)
        add("presenting","Don’t tap: present","Hold the case as if you’re presenting and talk with your hands. Don’t tap it.",quiet:quietFor)
        return TapRecordingScript(stretches:stretches)
    }

    struct Score:Equatable {
        var expected=0,found=0,missed=0,wrongSide=0,extra=0,falseTaps=0
        static func +(a:Score,b:Score)->Score{Score(expected:a.expected+b.expected,found:a.found+b.found,missed:a.missed+b.missed,wrongSide:a.wrongSide+b.wrongSide,extra:a.extra+b.extra,falseTaps:a.falseTaps+b.falseTaps)}
        var line:String{expected>0 ? "\(found) of \(expected) found, \(missed) missed, \(wrongSide) wrong side, \(extra) extra":"\(falseTaps) false"}
    }
    // Scores taps (seconds from the start) per stretch. In a stretch with no cues every tap is false; elsewhere a tap that
    // answers no cue is extra, and a tap on the other side from its cue is a wrong-side tap.
    func score(_ taps:[(t:Double,side:Side)])->[(name:String,score:Score)] {
        stretches.map{stretch in
            var score=Score()
            let inside=taps.filter{$0.t>=stretch.from && $0.t<stretch.to}
            if stretch.cues.isEmpty{score.falseTaps=inside.count;return (stretch.name,score)}
            var answered=0
            for cue in stretch.cues {
                let during=inside.filter{$0.t>=cue.at-Self.early && $0.t<cue.until}
                let right=during.filter{$0.side==cue.side}.count,wrong=during.count-right
                answered+=during.count
                score.expected+=cue.taps;score.found+=min(right,cue.taps);score.missed+=max(0,cue.taps-right)
                score.extra+=max(0,right-cue.taps);score.wrongSide+=wrong
            }
            score.extra+=inside.count-answered
            return (stretch.name,score)
        }
    }
    func summary(_ scores:[(name:String,score:Score)])->String {
        let total=scores.map(\.score).reduce(Score(),+)
        var lines=scores.map{"\($0.name): \($0.score.line)"}
        lines.append("All: \(total.found) of \(total.expected) found, \(total.missed) missed, \(total.wrongSide) wrong side, \(total.extra) extra, \(total.falseTaps) false")
        return lines.joined(separator:"\n")
    }

    enum Moment:Equatable{case ready(Stretch,left:Double),cue(Stretch,Cue,index:Int),quiet(Stretch,left:Double),done}
    func moment(at t:Double)->Moment {
        guard let stretch=stretches.first(where:{t>=$0.from && t<$0.to}) else{return .done}
        if stretch.cues.isEmpty{return t<stretch.from+Self.ready ? .ready(stretch,left:stretch.from+Self.ready-t):.quiet(stretch,left:stretch.to-t)}
        guard let index=stretch.cues.lastIndex(where:{$0.at<=t}) else{return .ready(stretch,left:stretch.cues[0].at-t)}
        return .cue(stretch,stretch.cues[index],index:index)
    }
}

// A small seeded generator, so a script's random order can be rebuilt in checks.
struct SplitMix:RandomNumberGenerator {
    private var state:UInt64
    init(_ seed:UInt64){state=seed}
    mutating func next()->UInt64{
        state &+= 0x9E3779B97F4A7C15
        var z=state;z=(z^(z>>30)) &* 0xBF58476D1CE4E5B9;z=(z^(z>>27)) &* 0x94D049BB133111EB
        return z^(z>>31)
    }
}

// What a recording folder holds besides the motion: the script, the directions the detectors used, and the live result.
struct TapRecordingManifest:Codable {
    var version=1
    var date:String
    var app:String
    var headphoneMotion:Bool
    var frontDirection:[Double]
    var backDirection:[Double]
    // Host uptime of the script's start; motion rows carry host uptime in their fourth field.
    var start:Double
    var script:TapRecordingScript
    var finished=false
    var live:[String:Int]?
}

// Writes one recording: motion.csv (the rows the tap detectors saw, in the helper's format), events.jsonl (accepted taps
// with their push, turned-down jolts, and the start of each stretch) and manifest.json.
final class TapRecorder {
    static let root=airPointerDataFolder.appendingPathComponent("TapRecordings",isDirectory:true)
    let folder:URL
    private(set) var manifest:TapRecordingManifest
    private(set) var taps:[(t:Double,side:TapRecordingScript.Side)]=[]
    private let motion:FileHandle,events:FileHandle
    // Host uptime minus sensor seconds, from the latest row, to put detector times on the script's clock.
    private var offset:Double?

    init(manifest:TapRecordingManifest) throws {
        let name=DateFormatter.tapRecordingName.string(from:Date())
        folder=Self.root.appendingPathComponent(name,isDirectory:true)
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true,attributes:[.posixPermissions:0o700])
        self.manifest=manifest
        motion=try closedCaseAppendingHandle(folder.appendingPathComponent("motion.csv"))
        events=try closedCaseAppendingHandle(folder.appendingPathComponent("events.jsonl"))
        try motion.write(contentsOf:Data("# sequence,service (11 accelerometer, 12 gyroscope),sensor microseconds,host uptime,x,y,z (1e-5 g or 1e-5 rad/s)\n".utf8))
        try saveManifest()
    }
    func write(_ rows:[[Double]]) {
        guard !rows.isEmpty else{return}
        var text=""
        for row in rows where row.count==7 {
            text+=row.map{$0==$0.rounded() && abs($0)<1e15 ? String(Int64($0)):String(format:"%.6f",$0)}.joined(separator:",")+"\n"
        }
        if let last=rows.last(where:{$0.count==7}){offset=last[3]-last[2]*1e-6}
        try? motion.write(contentsOf:Data(text.utf8))
    }
    func tap(since:Double,back:Bool,jolt:Double,push:SIMD3<Double>?) {
        let t=since+(offset ?? 0)
        taps.append((t-manifest.start,back ? .back:.front))
        var record:[String:Any]=["kind":"tap","t":t,"since":since,"side":back ? "back":"front","jolt":jolt]
        if let push {
            let size=max((push*push).sum().squareRoot(),1e-9)
            record["push"]=[push.x,push.y,push.z]
            record["alignFront"]=(push*Self.vector(manifest.frontDirection)).sum()/size
            record["alignBack"]=(push*Self.vector(manifest.backDirection)).sum()/size
        }
        append(record)
    }
    func note(_ text:String){append(["kind":"note","t":ProcessInfo.processInfo.systemUptime,"text":text])}
    func stretch(_ name:String){append(["kind":"stretch","t":ProcessInfo.processInfo.systemUptime,"name":name])}
    func finish(completed:Bool) {
        manifest.finished=completed
        if completed {
            let total=manifest.script.score(taps).map(\.score).reduce(TapRecordingScript.Score(),+)
            manifest.live=["expected":total.expected,"found":total.found,"missed":total.missed,"wrongSide":total.wrongSide,"extra":total.extra,"false":total.falseTaps]
        }
        try? saveManifest();try? motion.close();try? events.close()
    }
    private func append(_ record:[String:Any]) {
        guard var line=try? JSONSerialization.data(withJSONObject:record,options:.sortedKeys) else{return}
        line.append(0x0A);try? events.write(contentsOf:line)
    }
    private func saveManifest() throws {
        let encoder=JSONEncoder();encoder.outputFormatting=[.prettyPrinted,.sortedKeys]
        try encoder.encode(manifest).write(to:folder.appendingPathComponent("manifest.json"),options:.atomic)
    }
    static func vector(_ values:[Double])->SIMD3<Double>{values.count==3 ? SIMD3(values[0],values[1],values[2]):.zero}
}

extension DateFormatter {
    static let tapRecordingName:DateFormatter={let f=DateFormatter();f.locale=Locale(identifier:"en_US_POSIX");f.dateFormat="yyyy-MM-dd HH.mm.ss";return f}()
}

// Replays one recording through the tap detectors and scores it against the script. `front` and `back` replace the
// recorded directions, so a different way of choosing them can be compared on the same motion.
struct TapReplayResult {
    var taps:[(t:Double,side:TapRecordingScript.Side,alignment:Double)]
    var scores:[(name:String,score:TapRecordingScript.Score)]
}
func replayTapRecording(_ folder:URL,front:SIMD3<Double>?=nil,back:SIMD3<Double>?=nil) throws -> (TapRecordingManifest,TapReplayResult) {
    let manifest=try JSONDecoder().decode(TapRecordingManifest.self,from:Data(contentsOf:folder.appendingPathComponent("manifest.json")))
    var frontDetector=ClosedCaseTapDetector(),backDetector=ClosedCaseTapDetector()
    frontDetector.direction=front ?? TapRecorder.vector(manifest.frontDirection)
    backDetector.direction=back ?? TapRecorder.vector(manifest.backDirection)
    frontDetector.lowSampleRate=manifest.headphoneMotion;backDetector.lowSampleRate=manifest.headphoneMotion
    var taps:[(t:Double,side:TapRecordingScript.Side,alignment:Double)]=[],last:(t:Double,back:Bool)?
    for line in try String(contentsOf:folder.appendingPathComponent("motion.csv"),encoding:.utf8).split(separator:"\n") where !line.hasPrefix("#") {
        let row=line.split(separator:",").compactMap{Double($0)}
        guard row.count==7 else{throw LessonError.message("Invalid motion row in \(folder.lastPathComponent).")}
        let offset=row[3]-row[2]*1e-6
        let found=frontDetector.feed([row]).map{($0,false)}+backDetector.feed([row]).map{($0,true)}
        frontDetector.ignored=[];backDetector.ignored=[]
        for (event,isBack) in found {
            guard case .tap(let since,_,_)=event else{continue}
            // The same rule as the live session: the case rocking back right after a tap is not a tap on the other side.
            if let last,last.back != isBack,since-last.t<ClosedCaseSession.echoGap{continue}
            last=(since,isBack)
            let detector=isBack ? backDetector:frontDetector
            let push=detector.push(since:since) ?? .zero,size=max((push*push).sum().squareRoot(),1e-9)
            taps.append((since+offset-manifest.start,isBack ? .back:.front,(push*detector.direction).sum()/size))
        }
    }
    let scores=manifest.script.score(taps.map{($0.t,$0.side)})
    return (manifest,TapReplayResult(taps:taps,scores:scores))
}
// `--replay-taps <recording folder>...`: prints each recording's score as the current detectors see it.
func runTapReplay(_ paths:[String]) throws {
    let folders=paths.isEmpty ? ((try? FileManager.default.contentsOfDirectory(at:TapRecorder.root,includingPropertiesForKeys:nil)) ?? []).sorted{$0.path<$1.path}:paths.map{URL(fileURLWithPath:$0)}
    guard !folders.isEmpty else{throw LessonError.message("No tap recordings found in \(TapRecorder.root.path).")}
    for folder in folders {
        let (manifest,result)=try replayTapRecording(folder)
        print("\(folder.lastPathComponent)\(manifest.finished ? "":" (stopped early)")\(manifest.headphoneMotion ? ", headphone motion":"")")
        print(manifest.script.summary(result.scores).split(separator:"\n").map{"  "+$0}.joined(separator:"\n"))
        for side in [TapRecordingScript.Side.front,.back] {
            let alignments=result.taps.filter{$0.side==side}.map(\.alignment).sorted()
            guard !alignments.isEmpty else{continue}
            print(String(format:"  %@ taps line up with the learned direction: lowest %.2f, median %.2f",side.rawValue,alignments[0],alignments[alignments.count/2]))
        }
        if let live=manifest.live{print("  live: \(live["found"] ?? 0) of \(live["expected"] ?? 0) found, \(live["false"] ?? 0) false")}
    }
}

func runTapRecordingChecks() throws {
    func expect(_ ok:Bool,_ message:String) throws {if !ok{throw LessonError.message(message)}}
    let script=TapRecordingScript.standard(seed:7)
    try expect(script==TapRecordingScript.standard(seed:7),"The same seed builds the same script.")
    try expect(script.stretches.map(\.name)==["front","back","mixed","regrip","doubles","handling","presenting"],"The script runs its stretches in order.")
    let mixed=script.stretches[2].cues.map(\.side)
    try expect(mixed.filter{$0 == .front}.count==8 && mixed.filter{$0 == .back}.count==8,"Mixed cues are half front, half back.")
    try expect(zip(script.stretches,script.stretches.dropFirst()).allSatisfy{$0.to==$1.from} && script.end>200 && script.end<260,"Stretches follow on, about four minutes in all.")
    let front=script.stretches[0]
    try expect(script.moment(at:1) == .ready(front,left:3) && script.moment(at:4.5) == .cue(front,front.cues[0],index:0) && script.moment(at:script.end) == .done,"Each stretch opens with time to read it.")
    var taps:[(t:Double,side:TapRecordingScript.Side)]=front.cues.dropLast().map{($0.at+0.4,.front)}
    taps.append((front.cues[0].at+0.8,.front))
    taps.append((front.cues[1].at-0.2,.back))
    let doubles=script.stretches[4]
    taps+=[(doubles.cues[0].at+0.3,.front),(doubles.cues[0].at+0.6,.front),(doubles.cues[1].at+0.3,.back)]
    let handling=script.stretches[5];taps.append((handling.from+10,.front))
    let scores=Dictionary(uniqueKeysWithValues:script.score(taps).map{($0.name,$0.score)})
    try expect(scores["front"]==TapRecordingScript.Score(expected:12,found:11,missed:1,wrongSide:1,extra:1,falseTaps:0),"A front cue scores hits, a miss, a second tap as extra and a back tap as wrong side.")
    try expect(scores["doubles"]?.found==3 && scores["doubles"]?.missed==9,"A double cue wants two taps.")
    try expect(scores["handling"]?.falseTaps==1 && scores["presenting"]?.falseTaps==0,"Any tap while handling is false.")
    try expect(script.score([(front.cues[0].until+0.01,.front)])[0].1.found==1,"A late tap answers the next cue.")
    let encoded=try JSONEncoder().encode(script)
    try expect(try JSONDecoder().decode(TapRecordingScript.self,from:encoded)==script,"The script round-trips through the manifest.")
    // A written recording replays: one front and one back tap on their cues, then a still case that must not click.
    let rest=SIMD3(-0.8,-0.1,0.6),dir=ClosedCaseTapDetector.tapDirection,period=0.02
    let tapAt:[(t:Double,push:SIMD3<Double>)]=[(4.2,dir*0.5),(7.2,-dir*0.5)]
    var csv="# synthetic\n"
    for i in 0..<Int(16/period) {
        let t=Double(i)*period,stamp=1e9+t*1e6
        var a=rest,w=0.8
        for tap in tapAt{let k=Int(((t-tap.t)/period).rounded());if k==0{a=rest+tap.push;w=85}else if k==1{a=rest+SIMD3(0.2,0,0);w=70}else if (2...5).contains(k){w=30}}
        csv+="0,12,\(Int64(stamp-period*2.5e5)),\(500+(stamp-period*2.5e5)*1e-6),\(Int64(w*1e5)),0,0\n"
        csv+="0,11,\(Int64(stamp)),\(500+stamp*1e-6),\(Int64(a.x*1e5)),\(Int64(a.y*1e5)),\(Int64(a.z*1e5))\n"
    }
    let small=TapRecordingScript(stretches:[
        .init(name:"mixed",title:"",instruction:"",from:0,to:10,cues:[.init(at:4,until:6.7,side:.front,taps:1),.init(at:7,until:9.7,side:.back,taps:1)]),
        .init(name:"quiet",title:"",instruction:"",from:10,to:16,cues:[])])
    let folder=FileManager.default.temporaryDirectory.appendingPathComponent("syna-replay-check-\(UUID().uuidString)",isDirectory:true)
    defer{try? FileManager.default.removeItem(at:folder)}
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    try csv.write(to:folder.appendingPathComponent("motion.csv"),atomically:true,encoding:.utf8)
    let manifest=TapRecordingManifest(date:"",app:"",headphoneMotion:false,frontDirection:[dir.x,dir.y,dir.z],backDirection:[-dir.x,-dir.y,-dir.z],start:1500,script:small)
    try JSONEncoder().encode(manifest).write(to:folder.appendingPathComponent("manifest.json"))
    let (_,replayed)=try replayTapRecording(folder)
    let total=replayed.scores.map(\.score).reduce(TapRecordingScript.Score(),+)
    try expect(total.found==2 && total.missed==0 && total.wrongSide==0 && total.extra==0 && total.falseTaps==0,"A recording replays to its cued taps on the right sides.")
    try expect(replayed.taps.allSatisfy{$0.alignment>0.95},"Replayed taps report how well they line up with the direction.")
    let (_,swapped)=try replayTapRecording(folder,front:-dir,back:dir)
    try expect(swapped.scores[0].score.wrongSide==2,"Swapping the directions puts both taps on the wrong side.")
    print("PASS: tap recording script, scoring and manifest")
}

final class TapRecordingWindow:NSObject,NSWindowDelegate {
    let window=NSWindow(contentRect:NSRect(x:0,y:0,width:480,height:460),styleMask:[.titled,.closable,.miniaturizable],backing:.buffered,defer:false)
    private let liveSession:()->ClosedCaseSession?
    private weak var session:ClosedCaseSession?
    private var recorder:TapRecorder?,script:TapRecordingScript?,result:String?,lastFolder:URL?
    private let chip=StatusChip(),title=rkLabel("Record taps",22,.bold),instruction=rkWrap("",13)
    private let prompt=rkLabel("",40,.bold,.white),progress=rkLabel("",13,.regular,NSColor.white.withAlphaComponent(0.7))
    private let primary=RemoteButton("Start Recording"),reveal=RemoteButton("Show in Finder",style:.secondary)
    private var timer:Timer?,announcedStretch:String?,announcedCue:Double?

    init(session:@escaping()->ClosedCaseSession?) {
        liveSession=session
        super.init()
        instruction.preferredMaxLayoutWidth=432
        window.title="Sýna · Record Taps";window.delegate=self;window.isReleasedWhenClosed=false
        let stage=RemoteSurface(HomePalette.stage,radius:12);stage.translatesAutoresizingMaskIntoConstraints=false
        let inner=rkVStack([prompt,progress],spacing:10,align:.centerX);inner.translatesAutoresizingMaskIntoConstraints=false
        stage.addSubview(inner)
        NSLayoutConstraint.activate([inner.centerXAnchor.constraint(equalTo:stage.centerXAnchor),inner.centerYAnchor.constraint(equalTo:stage.centerYAnchor),stage.heightAnchor.constraint(equalToConstant:170)])
        primary.target=self;primary.action=#selector(primaryClicked);primary.keyEquivalent="\r"
        reveal.target=self;reveal.action=#selector(showInFinder)
        let top=rkHStack([rkLabel("DEVELOPER",11,.semibold,.secondaryLabelColor),rkSpacer(),chip],spacing:8)
        let actions=rkHStack([reveal,rkSpacer(),primary],spacing:10)
        let column=rkVStack([top,title,instruction,stage,rkSpacer(),actions],spacing:12)
        column.setCustomSpacing(16,after:top);column.setCustomSpacing(20,after:instruction)
        rkPin(column,in:window.contentView!,insets:NSEdgeInsets(top:20,left:24,bottom:20,right:24))
        for view in [top,instruction,stage,actions] as [NSView]{view.widthAnchor.constraint(equalTo:column.widthAnchor).isActive=true}
        window.setContentSize(NSSize(width:480,height:460));window.center()
        sync()
    }
    func show() {
        sync();window.makeKeyAndOrderFront(nil);NSApp.activate(ignoringOtherApps:true)
        if timer==nil{let tick=Timer(timeInterval:0.05,repeats:true){[weak self] _ in self?.tick()};RunLoop.main.add(tick,forMode:.common);timer=tick}
    }
    private var running:Bool{recorder != nil}
    private func tick() {
        if running,!Self.canRecord(session?.stage){finish(completed:false,reason:"The case stopped sending motion, so the recording ended. Connect the case, then record again.")}
        else if running,let recorder,ProcessInfo.processInfo.systemUptime-recorder.manifest.start>=recorder.manifest.script.end{finish(completed:true,reason:nil)}
        sync()
    }
    @objc private func primaryClicked() {
        if running{finish(completed:false,reason:"Recording cancelled. What was recorded so far is kept.");sync();return}
        guard let live=liveSession(),Self.canRecord(live.stage) else{return}
        let script=TapRecordingScript.standard(seed:UInt64(Date().timeIntervalSince1970*1000))
        func values(_ v:SIMD3<Double>)->[Double]{[v.x,v.y,v.z]}
        let app=(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?")+" ("+(Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?")+")"
        let manifest=TapRecordingManifest(date:ISO8601DateFormatter().string(from:Date()),app:app,headphoneMotion:live.usesHeadphoneMotion,
                                          frontDirection:values(live.frontTapDirection),backDirection:values(live.backTapDirectionInUse),
                                          start:ProcessInfo.processInfo.systemUptime,script:script)
        do{recorder=try TapRecorder(manifest:manifest)}catch{result="Couldn’t start a recording: \(error.localizedDescription)";sync();return}
        self.script=script;session=live;result=nil;announcedStretch=nil;announcedCue=nil
        lastFolder=recorder?.folder
        live.tapRecorder=recorder
        sync()
    }
    private func finish(completed:Bool,reason:String?) {
        guard let recorder else{return}
        session?.tapRecorder=nil
        recorder.finish(completed:completed)
        result=reason ?? recorder.manifest.script.summary(recorder.manifest.script.score(recorder.taps))
        self.recorder=nil
    }
    // Recording needs live motion and a calibrated case. The cursor or laser can be on or off: taps never act while recording.
    static func canRecord(_ stage:ClosedCaseStage?)->Bool{stage == .pointing || stage == .ready}
    static func waitingLabel(_ stage:ClosedCaseStage?)->String {
        switch stage {
        case nil,.off:return "Not connected"
        case .openLid,.connecting,.closeLid:return "Connecting"
        case .settling,.holding:return "Hold the case still"
        case .calibrating:return "Calibrate first"
        case .ready,.pointing:return "Ready"
        }
    }
    @objc private func showInFinder(){NSWorkspace.shared.activateFileViewerSelecting([lastFolder ?? TapRecorder.root])}
    private func sync() {
        reveal.isHidden=lastFolder==nil || running
        guard let recorder else {
            let stage=liveSession()?.stage,ready=Self.canRecord(stage)
            primary.title=lastFolder==nil ? "Start Recording":"Record Again";primary.isEnabled=ready
            chip.set(ready ? "Ready":Self.waitingLabel(stage),dot:ready)
            rkSetText(title,result==nil ? "Record taps":"Recording saved")
            rkSetText(instruction,result ?? (ready ? "About four minutes of cued taps on the front and back, a change of grip, double taps, then handling the case without tapping. Taps won’t click anything while it records. The raw motion is saved so the tap detection can be tested against it.":"Connect the closed case and finish calibrating first. Pointing doesn’t need to be on."))
            prompt.stringValue=lastFolder==nil ? "4 min":"Saved";progress.stringValue=lastFolder?.lastPathComponent ?? "cued taps, then no taps"
            return
        }
        primary.title="Stop";primary.isEnabled=true
        let t=ProcessInfo.processInfo.systemUptime-recorder.manifest.start
        let moment=recorder.manifest.script.moment(at:t)
        switch moment {
        case .ready(let stretch,let left),.quiet(let stretch,let left):
            if announcedStretch != stretch.name{announcedStretch=stretch.name;recorder.stretch(stretch.name);NSSound(named:"Tink")?.play()}
            rkSetText(title,stretch.title);rkSetText(instruction,stretch.instruction)
            if case .ready=moment{chip.set("Get ready",dot:false);prompt.stringValue=String(Int(left.rounded(.up)));progress.stringValue=stretch.cues.isEmpty ? "then \(Int(TapRecordingScript.quietFor)) s without tapping":"\(stretch.cues.count) cues"}
            else{chip.set("Recording",live:true);prompt.stringValue="Don’t tap";progress.stringValue="\(Int(left.rounded(.up))) s left"}
        case .cue(let stretch,let cue,let index):
            if announcedStretch != stretch.name{announcedStretch=stretch.name;recorder.stretch(stretch.name)}
            // A soft sound on each cue, so the cue can be followed while watching the case.
            if announcedCue != cue.at{announcedCue=cue.at;let pop=NSSound(named:"Pop");pop?.volume=0.4;pop?.play()}
            chip.set("Recording",live:true);rkSetText(title,stretch.title);rkSetText(instruction,stretch.instruction)
            prompt.stringValue=(cue.side == .front ? "Front":"Back")+(cue.taps==2 ? " twice":"")
            prompt.textColor=cue.side == .front ? .white:HomePalette.laser
            progress.stringValue="\(index+1) of \(stretch.cues.count)"
            return
        case .done:break
        }
        prompt.textColor = .white
    }
    func windowWillClose(_ notification:Notification) {
        if running{finish(completed:false,reason:nil)}
        timer?.invalidate();timer=nil
    }
}
