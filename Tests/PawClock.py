"""Build the pet seconds faces from our rig. No downloaded fonts or artwork."""
from pathlib import Path
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import newTable, TTFont
from fontTools.ttLib.tables.sbixStrike import Strike
from fontTools.ttLib.tables.sbixGlyph import Glyph

for k in range(3):
    family = f"ViePaw{k}"
    digits = [f"step{n}" for n in range(10)]
    order = [".notdef", "space"] + digits
    fb = FontBuilder(1024, isTTF=True)
    fb.setupGlyphOrder(order)
    fb.setupCharacterMap({**{48+i:d for i,d in enumerate(digits)},32:"space",58:"space"})
    fb.setupGlyf({g:TTGlyphPen(None).glyph() for g in order})
    fb.setupHorizontalMetrics({g:(1024,0) for g in order})
    fb.setupHorizontalHeader(ascent=832, descent=-192, lineGap=0)
    fb.setupNameTable(dict(familyName=family,styleName="Regular",fullName=family,
                           uniqueFontIdentifier=family+"-1",psName=family))
    fb.setupOS2(sTypoAscender=832,sTypoDescender=-192,usWinAscent=832,usWinDescent=192)
    fb.setupPost()
    table = newTable("sbix")
    strike = Strike(ppem=192,resolution=72)
    for number,digit in enumerate(digits):
        data=Path(f"Shared/Art.xcassets/PawStep{k}_{(10-number)%10}.imageset/pet.png").read_bytes()
        strike.glyphs[digit]=Glyph(glyphName=digit,originOffsetX=0,originOffsetY=-36,
                                    graphicType="png ",imageData=data)
    table.strikes[192]=strike
    fb.font["sbix"]=table
    target=f"Shared/{family}.ttf"
    fb.save(target)
    font=TTFont(target)
    assert len(set(font["sbix"].strikes[192].glyphs[g].imageData for g in digits))==10
    print("Ten unique pet seconds poses:", family)
