import AppKit
import ApplicationServices

// Clicker mode: what the case can do and what each gesture does in a presentation. Each one is a row in Settings.
enum ClickerGesture:String,CaseIterable {
    case frontTap,frontDouble,frontTriple,backTap,backDouble,backTriple,twistRight,twistLeft
    var title:String {
        switch self {
        case .frontTap:return "Tap the front"
        case .frontDouble:return "Tap the front twice"
        case .frontTriple:return "Tap the front three times"
        case .backTap:return "Tap the back"
        case .backDouble:return "Tap the back twice"
        case .backTriple:return "Tap the back three times"
        case .twistRight:return "Twist right"
        case .twistLeft:return "Twist left"
        }
    }
    var back:Bool{[.backTap,.backDouble,.backTriple].contains(self)}
    var taps:Int {
        switch self {
        case .frontTap,.backTap:return 1
        case .frontDouble,.backDouble:return 2
        case .frontTriple,.backTriple:return 3
        case .twistRight,.twistLeft:return 0
        }
    }
    static func tap(back:Bool,count:Int)->ClickerGesture?{allCases.first{$0.back==back && $0.taps==count}}
}

enum ClickerAction:String,CaseIterable {
    case none,nextSlide,previousSlide,laser,blackScreen,whiteScreen,startSlideshow,endSlideshow
    var title:String {
        switch self {
        case .none:return "Nothing"
        case .nextSlide:return "Next slide"
        case .previousSlide:return "Previous slide"
        case .laser:return "Laser dot on or off"
        case .blackScreen:return "Black screen"
        case .whiteScreen:return "White screen"
        case .startSlideshow:return "Start slideshow"
        case .endSlideshow:return "End slideshow"
        }
    }
    // The keys presentation remotes and slideshows use. Start differs by app; nil means nothing to send.
    func key(frontApp:String?)->(code:CGKeyCode,flags:CGEventFlags)? {
        switch self {
        case .none,.laser:return nil
        case .nextSlide:return (121,[]) // Page Down
        case .previousSlide:return (116,[]) // Page Up
        case .blackScreen:return (11,[]) // B
        case .whiteScreen:return (13,[]) // W
        case .endSlideshow:return (53,[]) // Esc
        case .startSlideshow:
            if let frontApp,frontApp.hasPrefix("com.apple.") && frontApp.contains("Keynote"){return (35,[.maskAlternate,.maskCommand])} // ⌥⌘P
            return (36,[.maskShift,.maskCommand]) // ⇧⌘Return, PowerPoint's "from the beginning"
        }
    }
    func post() {
        guard let key=key(frontApp:NSWorkspace.shared.frontmostApplication?.bundleIdentifier),
              let down=CGEvent(keyboardEventSource:nil,virtualKey:key.code,keyDown:true),
              let up=CGEvent(keyboardEventSource:nil,virtualKey:key.code,keyDown:false) else{return}
        down.flags=key.flags;up.flags=key.flags
        down.post(tap:.cghidEventTap);up.post(tap:.cghidEventTap)
    }
}

struct ClickerMap:Equatable {
    var actions:[ClickerGesture:ClickerAction]
    // Front is next at once, back is previous, more back taps blank the screen or show the laser dot.
    static let standard=ClickerMap(actions:[.frontTap:.nextSlide,.backTap:.previousSlide,.backDouble:.blackScreen,.backTriple:.laser])
    func action(_ gesture:ClickerGesture)->ClickerAction{actions[gesture] ?? .none}
    // The most taps in a row that mean something on that side. One means a tap acts at once, with no wait.
    func mostTaps(back:Bool)->Int{ClickerGesture.allCases.filter{$0.back==back && $0.taps>0 && action($0) != .none}.map(\.taps).max() ?? 1}
    var usesTwist:Bool{action(.twistRight) != .none || action(.twistLeft) != .none}
    var stored:[String:String]{Dictionary(uniqueKeysWithValues:ClickerGesture.allCases.map{($0.rawValue,action($0).rawValue)})}
    init(actions:[ClickerGesture:ClickerAction]){self.actions=actions}
    // A gesture left out and one set to nothing are the same map.
    static func ==(a:ClickerMap,b:ClickerMap)->Bool{ClickerGesture.allCases.allSatisfy{a.action($0)==b.action($0)}}
    init(stored:[String:String]?) {
        guard let stored else{self=Self.standard;return}
        var actions:[ClickerGesture:ClickerAction]=[:]
        for gesture in ClickerGesture.allCases{actions[gesture]=stored[gesture.rawValue].flatMap(ClickerAction.init(rawValue:)) ?? Self.standard.action(gesture)}
        self.actions=actions
    }
}

// Counts quick taps on one side. A run ends when `window` passes with no new tap, or at once when it reaches the most
// taps that mean anything, so a side with only a single tap assigned never waits.
struct ClickerTapCounter {
    static let window=0.4
    var most=1
    private(set) var count=0
    private var last:Double?
    mutating func tap(at t:Double)->[Int] {
        var done=poll(at:t)
        count+=1;last=t
        if count>=most{done.append(count);count=0;last=nil}
        return done
    }
    mutating func poll(at t:Double)->[Int] {
        guard let last,count>0,t-last>Self.window else{return []}
        let c=count;count=0;self.last=nil;return [c]
    }
    mutating func cancel(){count=0;last=nil}
}

func runClickerChecks() {
    var counter=ClickerTapCounter(most:1)
    selfCheck(counter.tap(at:1)==[1] && counter.poll(at:2)==[],"with only one tap assigned, a tap acts at once")
    counter=ClickerTapCounter(most:3)
    selfCheck(counter.tap(at:1)==[] && counter.poll(at:1.3)==[] && counter.poll(at:1.5)==[1],"a lone tap waits for a second, then counts as one")
    selfCheck(counter.tap(at:2)==[] && counter.tap(at:2.2)==[] && counter.tap(at:2.4)==[3],"three quick taps count at once")
    selfCheck(counter.tap(at:3)==[] && counter.tap(at:3.3)==[] && counter.poll(at:3.8)==[2],"two quick taps count as two")
    selfCheck(counter.tap(at:4)==[] && counter.tap(at:4.6)==[1] && counter.poll(at:5.1)==[1],"a slow second tap is its own tap")
    counter.cancel();_=counter.tap(at:6);counter.cancel();selfCheck(counter.poll(at:7)==[],"pausing drops a waiting tap")
    let standard=ClickerMap.standard
    selfCheck(standard.mostTaps(back:false)==1 && standard.mostTaps(back:true)==3 && !standard.usesTwist,"by default the front acts at once and the back counts up to three")
    selfCheck(ClickerMap(stored:standard.stored)==standard && ClickerMap(stored:nil)==standard,"the gesture map round-trips")
    var custom=ClickerMap(stored:["frontDouble":"previousSlide","twistLeft":"laser","backTap":"bogus"])
    selfCheck(custom.action(.frontDouble) == .previousSlide && custom.action(.backTap) == .previousSlide && custom.usesTwist && custom.mostTaps(back:false)==2,"stored choices apply, and unknown ones fall back")
    custom.actions[.frontTap] = ClickerAction.none
    selfCheck(ClickerGesture.tap(back:true,count:2) == .backDouble && ClickerGesture.tap(back:false,count:4)==nil,"tap counts name their gesture")
    selfCheck(ClickerAction.nextSlide.key(frontApp:nil)?.code==121 && ClickerAction.startSlideshow.key(frontApp:"com.apple.iWork.Keynote")?.code==35 &&
              ClickerAction.startSlideshow.key(frontApp:"com.microsoft.Powerpoint")?.code==36 && ClickerAction.laser.key(frontApp:nil)==nil,"actions send the presentation keys")
}
