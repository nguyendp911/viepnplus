import AudioToolbox
import CoreHaptics
import SwiftUI

/// Every short sound and every touch of the app. They are played as system sounds, so they follow the
/// silent switch, never stop somebody's music and stay quiet while a voice is being recorded.
@MainActor final class Feel {
    static let soundKey="feel.sound",touchKey="feel.touch"
    /// One tap of a pattern: when, how strong, how sharp, and how long. Zero is a single knock.
    typealias Beat=(at:Double,force:Float,edge:Float,long:Double)
    private static let shared=Feel()
    private static func on(_ key:String)->Bool {UserDefaults.standard.object(forKey:key) as? Bool ?? true}
    static var sound:Bool {on(soundKey)}
    static var touch:Bool {on(touchKey)}
    private var ids=[String:SystemSoundID]()
    private var last=[String:Double]()
    private var engine:CHHapticEngine?
    private var turn=0

    /// The same sound does not pile up on itself when the finger goes faster than it lasts.
    private func rested(_ name:String,_ gap:Double)->Bool {
        let now=CACurrentMediaTime()
        guard now-(last[name] ?? -100)>=gap else{return false}
        last[name]=now
        return true
    }
    private func ring(_ name:String,_ gap:Double) {
        guard Self.sound,rested(name,gap) else{return}
        if ids[name]==nil,let url=Bundle.main.url(forResource:name,withExtension:"wav") {
            var id:SystemSoundID=0
            if AudioServicesCreateSystemSoundID(url as CFURL,&id)==kAudioServicesNoError {ids[name]=id}
        }
        if let id=ids[name] {AudioServicesPlaySystemSound(id)}
    }
    private func knock(_ beats:[Beat]) {
        guard Self.touch,!beats.isEmpty,CHHapticEngine.capabilitiesForHardware().supportsHaptics,rested("touch",0.05) else{return}
        do {
            if engine==nil {
                let made=try CHHapticEngine()
                made.playsHapticsOnly=true
                made.isAutoShutdownEnabled=true
                made.resetHandler={Task {@MainActor in Feel.shared.engine=nil}}
                engine=made
            }
            let events=beats.map{b in
                CHHapticEvent(eventType:b.long>0 ? .hapticContinuous:.hapticTransient,
                              parameters:[CHHapticEventParameter(parameterID:.hapticIntensity,value:b.force),CHHapticEventParameter(parameterID:.hapticSharpness,value:b.edge)],
                              relativeTime:b.at,duration:b.long)
            }
            try engine?.start()
            try engine?.makePlayer(with:CHHapticPattern(events:events,parameters:[])).start(atTime:CHHapticTimeImmediate)
        } catch {engine=nil}
    }
    private static func give(_ name:String?,_ beats:[Beat],gap:Double=0.09) {
        if let name=name {shared.ring(name,gap)}
        shared.knock(beats)
    }

    /// A leaf of the calendar: it drags a little, then falls into place.
    static func page() {
        shared.turn=(shared.turn+1)%3
        guard shared.rested("page",0.11) else{return}
        give("page\(shared.turn)",[(0,0.22,0.15,0.09),(0.13,0.55,0.45,0)])
    }
    static func tick() {give(nil,[(0,0.45,0.6,0)])}
    static func done() {give("done",[(0,0.5,0.5,0),(0.10,0.65,0.6,0),(0.20,0.9,0.7,0)],gap:0.5)}
    static func pop() {give("pop",[(0,0.7,0.35,0)])}
    static func shutter() {give("shutter",[(0,0.8,0.9,0),(0.06,0.5,0.8,0)])}
    static func welcome() {
        var beats=[Beat]()
        for i in 0..<8 {
            let force:Float=0.25+0.07*Float(i)
            beats.append((at:Double(i)*0.085,force:force,edge:0.5,long:0))
        }
        give("welcome",beats,gap:3)
    }
    private static func purr()->[Beat] {
        var beats=[Beat]()
        for i in 0..<14 {
            let force:Float=0.30+0.023*Float(i%7)
            beats.append((at:Double(i)*0.075,force:force,edge:0.08,long:0.045))
        }
        return beats
    }
    /// The answer of a companion, numbered as in PawMotion: 1 stroke, 2 ball, 3 food, 4 come, 5 jump, 6 dance, 7 belly, 8 nose, 9 tail, 10 paw.
    static func pet(_ kind:Int,_ action:Int) {
        guard (0..<3).contains(kind) else{return}
        let voices=[["","purr","cat1","munch","cat0","cat2","cat2","purr","","cat1","cat0"],
                    ["","dog2","dog1","munch","dog0","dog2","dog1","dog2","","dog0","dog0"],
                    ["","rabbit1","rabbit0","munch","thump","rabbit1","thump","rabbit0","","thump","rabbit1"]]
        guard voices[kind].indices.contains(action) else{return}
        let name=voices[kind][action]
        let beats:[Beat]
        switch action {
        case 1,7:beats=kind==0 ? purr():[(0,0.35,0.2,0.12),(0.2,0.5,0.4,0)]
        case 2:beats=[(0,0.35,0.5,0),(0.80,0.7,0.5,0)]
        case 3:beats=[(0.02,0.45,0.75,0),(0.27,0.45,0.75,0),(0.50,0.45,0.75,0),(0.75,0.45,0.75,0)]
        case 5:beats=[(0.13,0.35,0.3,0),(0.70,0.85,0.25,0)]
        case 6:beats=kind==2 ? [(0,0.9,0.15,0),(0.19,0.9,0.15,0)]:[(0,0.5,0.5,0),(0.25,0.7,0.5,0)]
        case 8:beats=[(0,0.3,0.7,0),(0.60,0.95,0.6,0)]
        default:beats=[(0,0.55,0.4,0)]
        }
        give(name.isEmpty ? nil:name,beats,gap:name=="purr" ? 1.6:0.30)
    }
}

/// The switches in the personal page.
struct FeelSwitches:View {
    @AppStorage(Feel.soundKey) private var sound=true
    @AppStorage(Feel.touchKey) private var touch=true
    var body:some View {
        Toggle(isOn:$sound) {
            VStack(alignment:.leading,spacing:3) {
                Text("Âm thanh")
                Text("Tiếng lật lịch, tiếng từng bé. Im khi máy gạt nút im lặng.").font(.footnote).foregroundStyle(Porcelain.quiet)
            }
        }.accessibilityIdentifier("feel.sound").onChange(of:sound){_,on in if on {Feel.page()}}
        Toggle("Rung khi chạm",isOn:$touch).accessibilityIdentifier("feel.touch").onChange(of:touch){_,on in if on {Feel.tick()}}
        if sound || touch {
            HStack(spacing:8) {
                Button {Feel.page()} label:{Label("Lật lịch",systemImage:"calendar")}
                ForEach(0..<3,id:\.self){i in
                    Button(PetHome.read(i).name){Feel.pet(i,4)}
                }
            }.buttonStyle(SoftAction(wide:true)).labelStyle(.titleOnly).accessibilityHint("Nghe thử")
        }
    }
}
