"""Turn App/PawPose.swift and App/PawMotion.swift into one JavaScript module.

The Swift files stay the only source of truth. This is a line translator for the small subset of
Swift they use, checked against Swift itself by Tools/preview/check.sh."""
import re, sys, os

HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.join(HERE, "..", "..", "App")


def common(s):
    s = re.sub(r"///?[^\n]*", "", s)
    s = s.replace("Double.pi", "Math.PI")
    s = re.sub(r"\b(abs|min|max|sin|cos|sqrt|exp|hypot|atan2)\(", r"Math.\1(", s)
    s = re.sub(r"\(([^()]*(?:\([^()]*\)[^()]*)*)\)\.rounded\(\.up\)", r"Math.ceil(\1)", s)
    while ".truncatingRemainder(dividingBy:" in s:
        i = s.index(".truncatingRemainder(dividingBy:")
        a = i - 1; d = 0
        while True:                       # the receiver is always parenthesised
            d += (s[a] == ")") - (s[a] == "(")
            if d == 0: break
            a -= 1
        b = i + len(".truncatingRemainder(dividingBy:"); e = b; d = 1
        while d:
            d += (s[e] == "(") - (s[e] == ")"); e += 1
        s = s[:a] + "(" + s[a:i] + "%(" + s[b:e] + ")" + s[e:]
    s = re.sub(r"\b(Double|Int)\(", "(", s)
    s = re.sub(r"for (\w+) in 0\.\.<([^{]+?) \{", lambda m: f"for(let {m[1] if m[1] != '_' else '_i'}=0;{m[1] if m[1] != '_' else '_i'}<{m[2]};{m[1] if m[1] != '_' else '_i'}++) {{", s)
    s = re.sub(r"\bwhile ([^{\n]+?) \{", r"while (\1) {", s)
    s = re.sub(r"\bif (?!\()([^{\n]+?) \{", r"if (\1) {", s)
    s = re.sub(r"\bif (\([^{\n]*?) \{", r"if (\1) {", s)
    s = s.replace(".append(", ".push(").replace(".count", ".length")
    s = re.sub(r"\b(let|var) ", "let ", s)
    return s


def functions(s, method):
    def f(m):
        args = re.sub(r"_ |:\[?[\w.]+\]?", "", m[2])
        return ("" if method else "function ") + f"{m[1]}({args}) {{"
    s = re.sub(r"(?:private |mutating |static )*func (\w+)\(([^)]*)\)(?:->[\w.]+)? \{", f, s)
    return s


def pose():
    s = open(os.path.join(APP, "PawPose.swift")).read().replace("import Foundation", "")
    s = re.sub(r"struct (\w+) \{.*?init\(([^)]*)\) \{(.*?)\}\n\}", lambda m: f"class {m[1]} {{ constructor({re.sub(r'_ |:[A-Za-z]+', '', m[2])}) {{{m[3].replace('self.', 'this.')}}} }}", s, flags=re.S)
    cut = s.index("final class PawSpring")
    top, classes = s[:cut], s[cut:]
    top = functions(common(top), False)
    classes = classes.replace("final class", "class")
    out = []
    depth = 0
    for line in classes.split("\n"):
        bare = line.strip()
        if depth == 1 and re.match(r"(private )?(let|var) ", bare):      # stored properties
            bare = re.sub(r"^(private )?(let|var) ", "", bare)
            for part in re.split(r",(?=\w+(?:=|:))", bare):
                name = re.match(r"\w+", part)[0]
                val = part.split("=", 1)[1] if "=" in part else "0"
                val = re.sub(r"\b(Paw\w+)\(", r"new \1(", val)
                out.append(f"    {name}={val};")
        else:
            out.append(line)
        depth += line.count("{") - line.count("}")
    classes = "\n".join(out)
    classes = re.sub(r"\binit\(([^)]*)\) \{", lambda m: "constructor(" + re.sub(r"_ |:\[?[\w.]+\]?", "", m[1]) + ") {", classes)
    classes = functions(common(classes), True).replace("self.", "this.")
    s = top + classes
    s = re.sub(r"(?<!new )(?<!class )\b(PawVec|PawTurn|PawJoint|PawSpring)\(", r"new \1(", s)
    s = re.sub(r"let (\w+)=([^;\n]*)$", r"let \1=\2;", s, flags=re.M)
    s = re.sub(r"let (\w+) = ", r"let \1 = ", s)
    # a line that starts with a bracket would otherwise continue the previous one
    s = re.sub(r"([^\s{};,(+\-*/&|?:=])$", r"\1;", s, flags=re.M)
    s = re.sub(r"\}\s*;?\n(\s*)else", r"}\n\1else", s)
    return s


def motion():
    s = open(os.path.join(APP, "PawMotion.swift")).read().replace("import Foundation", "")
    s = s.replace("enum Beat:Int,CaseIterable { case ready, bound, greet, chase, sniff, dance, home, rest }", "")
    s = s.replace("struct PawMotion {", "class PawMotion {")
    s = re.sub(r"let duration:Double\n", "let duration=0\n", s)
    s = re.sub(r"case \.(\w+):", r'case "\1":', s)
    s = re.sub(r'case \.(\w+),\.(\w+):', r'case "\1": case "\2":', s)
    s = re.sub(r"(beat ?(?:==|=) ?)\.(\w+)", r'\1"\2"', s).replace("Beat.ready", '"ready"')
    s = re.sub(r"switch (\w+) \{", r"switch (this.\1) {", s).replace("switch (this.mode)", "switch (mode)")
    names = "x z yaw goal depth speed stridePhase height verticalSpeed elapsed idle action age ballOrigin throwEnd direction radius beat beatTime landing windup cruise dancing danceTime chasing waving sniffing resting ballX ballY".split()
    out, depth, sw = [], 0, []
    for line in s.split("\n"):
        bare = line.strip()
        if depth == 1 and re.match(r"(private(\(set\))? )?var \w+(:\w+)? ?[={]|(private(\(set\))? )?var \w+:\w+ \{", bare):
            bare = re.sub(r"^(private(\(set\))? )?var ", "", bare)
            if "{" in bare:
                name = re.match(r"\w+", bare)[0]; body = bare[bare.index("{") + 1:]
                one = body.rstrip().endswith("}")
                line = f"get {name}() {{" + ("return " if one else "") + body
                line = "@@" + line
            else:
                for part in re.split(r",(?=\w+=)", bare): out.append("@@    " + part + ";")
                depth += 0; continue
        out.append(line)
        depth += line.count("{") - line.count("}")
    s = "\n".join(out)
    s = functions(common(s), True)
    s = s.replace("(dt,asleep,still,rabbit,dog=false)", "(dt,asleep,still,rabbit,dog)")
    s = s.replace("(mode,target=0,back=0)", "(mode,target=0,back=0)")
    s = re.sub(r"perform\(step,rabbit:rabbit,dog:dog\)", "this.perform(step,rabbit,dog)", s)
    s = s.replace("Self.length(", "PawMotion.length(").replace("    length(mode)", "    static length(mode)")
    s = re.sub(r"static length\(mode\) \{", "static length(mode) {return ", s)
    fixed = []
    for line in s.split("\n"):
        if line.startswith("@@    "): fixed.append(line[2:]); continue
        g = line.startswith("@@"); line = line[2:] if g else line
        head = ""
        if g: i = line.index("{") + 1; head, line = line[:i], line[i:]
        if "static length" not in line and not re.match(r"\s*(trigger|perform|advance|hold)\(", line):
            line = re.sub(r"(?<![\w.\"])(" + "|".join(names) + r")(?![\w\"(:])", r"this.\1", line)
            line = re.sub(r"\? (" + "|".join(names) + r"):", r"? this.\1:", line)
        line = re.sub(r"let (\w+):Double=", r"let \1=", line)
        fixed.append("    " + head + line if g else line)
    s = "\n".join(fixed)
    # switch cases never fall through in Swift
    s = re.sub(r'(?<!\{)\n(\s*)(case |default:)', r'\n\1break;\2', s)
    s = re.sub(r'(switch \([^)]*\) \{\n\s*)break;', r'\1', s)
    s = re.sub(r"return Math\.PI", "return Math.PI", s)
    return s


code = pose() + "\n" + motion() + "\nexport {PawPose,PawMotion,PawVec,PawTurn,pawSpin,pawBoth,pawBack};\n"
open(sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "paw.mjs"), "w").write(code)
