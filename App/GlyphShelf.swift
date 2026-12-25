import SwiftUI
enum GlyphShelf {
    static let titles = ["Cảm xúc","Động vật","Thiên nhiên","Ẩm thực","Đi muôn nơi","Lễ hội & tình yêu"]
    static let groups:[[String]] = [
        "😀 😃 😄 😁 😆 😅 🤣 😂 🙂 🙃 🫠 😉 😊 😇 🥰 😍 🤩 😘 😗 ☺️ 😚 😙 🥲 😋 😛 😜 🤪 😝 🤑 🤗 🤭 🫢 🫣 🤫 🤔 🫡 🤐 🤨 😐 😑 😶 🫥 😏 😒 🙄 😬 🤥 😌 😔 😪 🤤 😴 😷 🤒 🤕 🤢 🤮 🤧 🥵 🥶 🥴 😵 🤯 🤠 🥳 🥸 😎 🤓 🧐 😕 🫤 😟 🙁 ☹️ 😮 😯 😲 😳 🥺 🥹 😦 😧 😨 😰 😥 😢 😭 😱 😖 😣 😞 😓 😩 😫 🥱 😤 😡 😠 🤬 😈 👿 💀 🤡 👻 👽 🤖 😺 😸 😹 😻 😼 😽 🙀 😿 😾 🙈 🙉 🙊".components(separatedBy:" "),
        "🐶 🐱 🐭 🐹 🐰 🦊 🐻 🐼 🐨 🐯 🦁 🐮 🐷 🐽 🐸 🐵 🐒 🐔 🐧 🐦 🐤 🐣 🐥 🦆 🦅 🦉 🦇 🐺 🐗 🐴 🦄 🐝 🪱 🐛 🦋 🐌 🐞 🐜 🪰 🪲 🪳 🦟 🦗 🕷️ 🕸️ 🦂 🐢 🐍 🦎 🦖 🦕 🐙 🦑 🦐 🦞 🦀 🪼 🐡 🐠 🐟 🐬 🐳 🐋 🦈 🦭 🐊 🐅 🐆 🦓 🦍 🦧 🦣 🐘 🦛 🦏 🐪 🐫 🦒 🦘 🦬 🐃 🐂 🐄 🐎 🐖 🐏 🐑 🦙 🐐 🦌 🐕 🐩 🦮 🐈 🪽 🪶 🐓 🦃 🦤 🦚 🦜 🦢 🪿 🦩 🕊️ 🐇 🦝 🦨 🦡 🦫 🦦 🦥 🐁 🐀 🐿️ 🦔 🐾 🐉 🐲".components(separatedBy:" "),
        "🌵 🎄 🌲 🌳 🌴 🪵 🌱 🌿 ☘️ 🍀 🎍 🪴 🎋 🍃 🍂 🍁 🪺 🪹 🍄 🐚 🪸 🪨 🌾 💐 🌷 🪷 🌹 🥀 🌺 🌸 🌼 🌻 🪻 🌞 🌝 🌛 🌜 🌚 🌕 🌖 🌗 🌘 🌑 🌒 🌓 🌔 🌙 🌎 🌍 🌏 🪐 💫 ⭐️ 🌟 ✨ ⚡️ ☄️ 💥 🔥 🌪️ 🌈 ☀️ 🌤️ ⛅️ 🌥️ ☁️ 🌦️ 🌧️ ⛈️ 🌩️ 🌨️ ❄️ ☃️ ⛄️ 🌬️ 💨 💧 💦 🫧 ☔️ 🌊 🌫️".components(separatedBy:" "),
        "🍏 🍎 🍐 🍊 🍋 🍌 🍉 🍇 🍓 🫐 🍈 🍒 🍑 🥭 🍍 🥥 🥝 🍅 🍆 🥑 🫛 🥦 🥬 🥒 🌶️ 🫑 🌽 🥕 🫒 🧄 🧅 🥔 🍠 🫚 🥐 🥯 🍞 🥖 🥨 🧀 🥚 🍳 🧈 🥞 🧇 🥓 🥩 🍗 🍖 🦴 🌭 🍔 🍟 🍕 🫓 🥪 🥙 🧆 🌮 🌯 🫔 🥗 🥘 🫕 🥫 🍝 🍜 🍲 🍛 🍣 🍱 🥟 🦪 🍤 🍙 🍚 🍘 🍥 🥠 🥮 🍢 🍡 🍧 🍨 🍦 🥧 🧁 🍰 🎂 🍮 🍭 🍬 🍫 🍿 🍩 🍪 🌰 🥜 🫘 🍯 🥛 🫖 ☕️ 🍵 🧃 🧋 🧊 🥢 🍽️ 🥣".components(separatedBy:" "),
        "🚗 🚕 🚙 🚌 🚎 🏎️ 🚓 🚑 🚒 🚐 🛻 🚚 🚛 🚜 🛵 🏍️ 🛺 🚲 🛴 🛹 🛼 🚏 🛣️ 🛤️ 🚂 🚃 🚄 🚅 🚆 🚇 🚈 🚉 🚊 🚝 🚞 🚋 🚠 🚡 🚟 ✈️ 🛫 🛬 🛩️ 💺 🛰️ 🚀 🛸 🚁 🛶 ⛵️ 🚤 🛥️ 🛳️ ⛴️ 🚢 ⚓️ 🛟 🪝 🗺️ 🗿 🗽 🗼 🏰 🏯 🏟️ 🎡 🎢 🎠 ⛲️ ⛱️ 🏖️ 🏝️ 🏜️ 🌋 ⛰️ 🏔️ 🗻 🏕️ ⛺️ 🛖 🏠 🏡 🏘️ 🏢 🏭 🏥 🏦 🏨 🏫 💒 🏛️ ⛪️ 🕌 🛕 🕍 🕋 🌉 🌁 🌃 🏙️ 🌄 🌅 🌆 🌇 🌌 🎑 🏞️ 🎆 🎇".components(separatedBy:" "),
        "🎉 🎊 🎈 🎁 🎀 🎏 🏮 🧧 🎐 🪭 🎎 🎃 🎗️ 🏆 🥇 🥈 🥉 🏅 🎖️ ❤️ 🧡 💛 💚 💙 💜 🤎 🖤 🤍 🩷 🩵 🩶 💔 ❣️ 💕 💞 💓 💗 💖 💘 💝 💟 💌 💍 💎 👑 🎓 🧸 🪄 🔮 🪩 🎨 🎼 🎹 🎷 🎺 🎻 🪕 🎸 🥁 🪘 🎤 🎧 🎬 🎭 🎯 🎲 🧩 ♟️ ⚽️ 🏀 🏈 ⚾️ 🥎 🎾 🏐 🏉 🥏 🎱 🪁 🏓 🏸 🥅 ⛳️ 🛷 🥌 🥊 🥋 🥽 🏹 🛝".components(separatedBy:" ")
    ]
}
struct RaisedGlyph:View {
    let symbol:String
    let side:CGFloat
    var body:some View {
        Text(verbatim:symbol).font(.system(size:side*0.80)).frame(width:side,height:side)
            .shadow(color:.white.opacity(0.85),radius:0,y:-side*0.014)
            .shadow(color:.black.opacity(0.35),radius:side*0.025,y:side*0.045)
    }
}
struct EmojiPanel:View {
    @State private var group=0
    let add:(String)->Void
    var body:some View {
        VStack(alignment:.leading) {
            Picker("Emoji iPhone",selection:$group) {
                ForEach(GlyphShelf.titles.indices,id:\.self){i in Text(GlyphShelf.titles[i]).tag(i)}
            }
            LazyVGrid(columns:Array(repeating:GridItem(.adaptive(minimum:56)),count:1)) {
                ForEach(GlyphShelf.groups[group],id:\.self){s in
                    Button {add(s)} label:{RaisedGlyph(symbol:s,side:52)}.buttonStyle(.plain)
                }
            }
        }
    }
}
