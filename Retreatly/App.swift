import AVFoundation
import SwiftUI

@main struct RetreatlyApp: App {
    var body: some Scene { WindowGroup { Screen() } }
}

extension Color {
    init(_ n: Int) {
        self.init(red:Double(n >> 16)/255, green:Double(n >> 8 & 255)/255, blue:Double(n & 255)/255)
    }
}

struct Sun: View, Animatable {
    var animatableData: Double { get { progress } set { progress = newValue } }
    var progress: Double
    var body: some View {
        Canvas { c, size in
            let x = size.width/2, y = size.height*0.86
            let r = min(x/2.5,y/2.7)
            let h = y-progress*r*0.65
            let center = CGPoint(x:x,y:h)
            c.fill(Path(CGRect(origin:.zero,size:size)),with:.radialGradient(Gradient(colors:[.orange.opacity(0.55),.orange.opacity(0)]),center:center,startRadius:0,endRadius:r*2.35))
            var sky = c
            sky.clip(to:Path(CGRect(x:0,y:0,width:size.width,height:y)))
            let disk = Path(ellipseIn:CGRect(x:x-r,y:h-r,width:r*2,height:r*2))
            sky.fill(disk,with:.linearGradient(Gradient(colors:[.yellow.opacity(0.8),.orange.opacity(0.15)]),startPoint:CGPoint(x:x,y:h-r),endPoint:center))
            sky.stroke(disk,with:.foreground,lineWidth:2)
            for i in 0...12 {
                let a = Double(i)*Double.pi/12
                func point(_ d: Double) -> CGPoint { CGPoint(x:x+cos(a)*r*d,y:h-sin(a)*r*d) }
                var ray = Path()
                ray.move(to:point(1.23))
                ray.addLine(to:point(i%2 == 0 ? 1.94 : 1.63))
                sky.stroke(ray,with:.foreground,lineWidth:1)
            }
            for sign in [-1.0,1.0] {
                var arc = Path()
                arc.move(to:CGPoint(x:x,y:y))
                arc.addQuadCurve(to:CGPoint(x:x+sign*r*2.48,y:y+r*0.34),control:CGPoint(x:x+sign*r*1.35,y:y-r*0.05))
                c.stroke(arc,with:.foreground,lineWidth:1.3)
            }
        }.accessibilityHidden(true)
    }
}

final class Player: ObservableObject {
    @Published private(set) var run: Session?
    @Published var soundFailed = false
    private var boundary = GongBoundary()
    private var gong: AVAudioPlayer?

    private var loaded: Gong?
    private var selected: Gong {
        Gong.stored(UserDefaults.standard.string(forKey: "gong"))
    }

    func ring(_ choice: Gong? = nil) {
        let tone = choice ?? selected
        guard let resource = tone.resource else {
            gong?.stop()
            soundFailed = false
            return
        }
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try audio.setActive(true)
            if loaded != tone {
                gong?.stop()
                guard let url = Bundle.main.url(forResource: resource, withExtension: "wav") else {
                    soundFailed = true
                    return
                }
                gong = try AVAudioPlayer(contentsOf: url)
                loaded = tone
            }
            gong?.currentTime = 0
            soundFailed = gong?.play() != true
        } catch { soundFailed = true }
    }

    func start(_ plan: Plan) {
        gong?.stop()
        boundary = GongBoundary()
        let now = Date()
        run = Session(plan: plan, anchor: now)
        check(active: true, now: now)
    }

    func stop() {
        gong?.stop()
        run = nil
    }

    func update(skip: Bool) {
        guard var current = run else { return }
        let now = Date()
        if skip { current.skip(now) } else { current.toggle(now) }
        if current.paused { gong?.stop() }
        run = current
        check(active: true, now: now)
    }

    func check(active: Bool, now: Date = Date()) {
        guard let run else { return }
        if boundary.shouldRing(run, at: now, active: active) { ring() }
        if run.elapsed(now) >= run.plan.total { self.run = nil }
    }
}

struct Screen: View {
    @Environment(\.colorScheme) var theme
    @Environment(\.scenePhase) var phase
    @Environment(\.accessibilityReduceMotion) var reduce
    @AppStorage("gong") private var storedTone = Gong.deep.rawValue
    private var tone: Gong { Gong.stored(storedTone) }
    @AppStorage("settings") var stored = "4442"
    @State private var expanded = false
    @StateObject var player = Player()
    var dark: Bool { theme == .dark }
    var paper: Color { Color(dark ? 0x302019 : 0xFFF0D6) }
    var gold: Color { Color(dark ? 0xFFCB6D : 0xAD5708) }
    var button: Color { Color(dark ? 0xF3B44E : 0xFFAF32) }
    var values: [Int] {
        let v = stored.map { Int(String($0)) ?? -1 }
        guard v.count == 4, v.prefix(3).allSatisfy({ (0...4).contains($0) }), (0...3).contains(v[3]) else { return [4,4,4,2] }
        return v
    }
    var body: some View {
        GeometryReader { geo in
            ScrollView {
                Group {
                    if let run = player.run {
                        TimelineView(.periodic(from:run.anchor,by:1)) { _ in
                            practice(run,Date(),geo.size.height)
                        }.transition(.opacity)
                    } else { home(geo.size.height).transition(.opacity) }
                }.padding(.horizontal,22)
            }.safeAreaInset(edge:.bottom) {
                if let run = player.run { controls(run).transition(.opacity) }
            }
        }.background(paper.ignoresSafeArea()).foregroundStyle(Color(dark ? 0xFFF2DA : 0x40200E))
        .fontDesign(.serif).tint(gold)
        .onChange(of:phase) { _, state in if state == .active { player.check(active: false) } }
    }

    func row(_ i: Int) -> some View {
        let labels = i == 3 ? [tone == .silent ? "Тишина" : "Гонг","Вводное","Редкое","Полное"] : ["Выкл.","5","10","15","20"]
        let title = i == 3 ? "Сопровождение" : Stage.allCases[i].name
        let n = values[i]
        let value = labels[n] + (i != 3 && n > 0 ? " мин" : "")
        func select(_ k: Int) {
            var v = values
            v[i] = min(labels.count-1,max(0,k))
            stored = v.map(String.init).joined()
        }
        return VStack(spacing:2) {
            HStack {
                Text(title).font(.title3.bold())
                Spacer()
                if i != 3 { Text(value).foregroundStyle(gold) }
            }
            GeometryReader { geo in
                let step = max(1,(geo.size.width-40)/CGFloat(labels.count-1))
                ZStack(alignment:.leading) {
                    Capsule().fill(Color(dark ? 0xA68A70 : 0xC7AB8F)).frame(width:step*CGFloat(labels.count-1),height:3)
                    Capsule().fill(gold).frame(width:step*CGFloat(n),height:3)
                    ForEach(labels.indices,id:\.self) { k in
                        let d: CGFloat = k == n ? 20 : 8
                        Circle().fill(k <= n ? gold : Color(dark ? 0xA68A70 : 0xC7AB8F))
                            .frame(width:d,height:d).offset(x:step*CGFloat(k)-d/2)
                    }
                }.padding(.leading,20).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
                .contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged {
                    select(Int((($0.location.x-20)/step).rounded()))
                })
            }.frame(height:44)
            HStack(spacing:0) {
                ForEach(labels.indices,id:\.self) { k in
                    if k > 0 { Spacer(minLength:0) }
                    Text(labels[k]).font(.footnote.bold()).onTapGesture { select(k) }
                }
            }.padding(.top,-7)
        }.opacity(i != 3 && n == 0 ? 0.65 : 1)
        .sensoryFeedback(.selection,trigger:n)
        .accessibilityElement(children:.ignore).accessibilityLabel(title).accessibilityValue(value)
        .accessibilityAdjustableAction { select(n + ($0 == .increment ? 1 : -1)) }
    }

    func home(_ height: CGFloat) -> some View {
        let plan = Plan(minutes:values.prefix(3).map { $0*5 },mode:values[3])
        return VStack(spacing:14) {
            Sun(progress:0).foregroundStyle(gold).frame(height:72)
            Text("Ретритный час").font(.largeTitle.bold())
            Spacer(minLength:0)
            ForEach(0..<4) { i in row(i) }
            HStack(spacing: 20) {
                Menu {
                    Picker("Гонг", selection: Binding(
                        get: { tone },
                        set: { choice in
                            storedTone = choice.rawValue
                            player.ring(choice)
                        }
                    )) {
                        ForEach(Gong.allCases, id: \.self) { item in
                            Text(item.title).tag(item)
                        }
                    }.pickerStyle(.inline)
                } label: {
                    Label(tone == .silent ? tone.title : tone.title + " гонг", systemImage: "chevron.down")
                        .frame(minHeight: 44)
                }
                Button { player.ring(tone) } label: {
                    Image(systemName: tone == .silent ? "speaker.slash" : "speaker.wave.2")
                        .frame(width: 44, height: 44)
                }.disabled(tone == .silent)
                    .accessibilityLabel(tone == .silent ? "Гонг выключен" : "Послушать гонг")
            }.font(.subheadline.bold())
            if player.soundFailed {
                Text("Не удалось воспроизвести гонг").font(.footnote)
            }
            Spacer(minLength:0)
            Text("\(plan.total/60) минут").font(.largeTitle)
            Button {
                withAnimation(.easeInOut(duration: reduce ? 0.2 : 1.2)) { player.start(plan) }
            } label: {
                Text("Начать практику").font(.title2.bold()).frame(maxWidth:.infinity).padding()
                    .background(button,in:RoundedRectangle(cornerRadius:16)).foregroundStyle(Color(0x351A09))
            }.disabled(plan.total == 0).opacity(plan.total == 0 ? 0.45 : 1)
        }.padding(.vertical,14).frame(minHeight:height)
    }

    func practice(_ run: Session,_ now: Date,_ height: CGFloat) -> some View {
        let plan = run.plan
        let t = run.elapsed(now)
        let pos = run.position(now)
        let remaining = pos?.remaining ?? 0
        let progress = Double(max(0,t))/Double(plan.total)
        return VStack(spacing:18) {
            if let pos { Text("ЭТАП \(pos.index+1) ИЗ \(plan.stages.count)").tracking(3) }
            Text(pos?.stage.name ?? "Завершено").font(.largeTitle.bold())
            Spacer(minLength:0)
            Sun(progress:progress).scaleEffect(reduce || expanded ? 1 : 0.64).onAppear {
                withAnimation(.easeInOut(duration: 1.2)) { expanded = true }
            }.onDisappear { expanded = false }.animation(reduce || run.paused ? nil : .linear(duration:1),value:progress).foregroundStyle(gold).frame(height:height*0.23)
            HStack {
                ForEach(plan.stages.indices,id:\.self) { i in
                    let length = plan.length(plan.stages[i])
                    let fill = i < (pos?.index ?? 0) ? 1.0 : i == pos?.index ? Double(length-remaining)/Double(length) : 0
                    ProgressView(value:fill)
                }
            }
            Text(String(format:"%02d:%02d",remaining/60,remaining%60)).font(.system(size:86,design:.serif)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
            if let pos, let cue = plan.cue(pos.stage,at:plan.length(pos.stage)-remaining) {
                Text(cue).font(cue.count < 25 ? .largeTitle.italic() : .title3.italic())
            }
            Spacer(minLength:0)
        }.multilineTextAlignment(.center).padding(.vertical,22).frame(minHeight:max(0,height-120))
        .onChange(of:t,initial:true) { _,_ in player.check(active: phase == .active) }
    }

    func controls(_ run: Session) -> some View {
        HStack {
            Button { player.stop() } label: {
                Image(systemName:"stop.fill").frame(width:52,height:52).overlay(Circle().stroke())
            }.accessibilityLabel("Остановить")
            Spacer()
            Button { player.update(skip:false) } label: {
                Image(systemName:run.paused ? "play.fill" : "pause.fill").font(.largeTitle)
                    .frame(width:88,height:88).background(button,in:Circle()).foregroundStyle(Color(0x351A09))
            }.accessibilityLabel(run.paused ? "Продолжить" : "Пауза")
            Spacer()
            Button { player.update(skip:true) } label: {
                Image(systemName:"forward.end.fill").frame(width:52,height:52).overlay(Circle().stroke())
            }.accessibilityLabel("Пропустить")
        }.padding(.horizontal,32).padding(.vertical,10).background(paper)
    }
}
