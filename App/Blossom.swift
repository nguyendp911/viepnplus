import SwiftUI

struct PressDepth:ButtonStyle {
    @Environment(\.accessibilityReduceMotion) var reduced
    @AppStorage("motion") var motion = true
    func makeBody(configuration:Configuration)->some View {
        let down = configuration.isPressed && motion && !reduced
        return configuration.label
            .scaleEffect(down ? 0.93 : 1)
            .rotation3DEffect(.degrees(down ? 9 : 0),axis:(x:1,y:0,z:0))
            .animation(.spring(response:0.28,dampingFraction:0.66),value:down)
    }
}
