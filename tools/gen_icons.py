"""Tai icon Lucide (ISC) va sinh qml/components/Icons.qml (path SVG cho QML Shape).
Chay: python tools/gen_icons.py   (can mang; chi dung thu vien chuan)"""
import re, sys, urllib.request, pathlib
import xml.etree.ElementTree as ET

ICONS = """house calendar users layers clipboard-check chart-column settings bell plus circle-check clock
gamepad-2 map-pin search funnel headphones video ellipsis-vertical check x briefcase user chevron-down
chevron-left chevron-right chevron-up log-out pencil user-x user-check user-plus send refresh-cw mail phone
wifi-off inbox trash theater mic camera lightbulb shield-check info eye eye-off lock circle-x
calendar-x calendar-check list-checks timer monitor wrench ban arrow-left check-check cloud-off""".split()
BASE = "https://raw.githubusercontent.com/lucide-icons/lucide/main/icons/%s.svg"

def f(v):
    return ("%.3f" % float(v)).rstrip("0").rstrip(".")

def circle(cx, cy, r):
    cx, cy, r = float(cx), float(cy), float(r)
    return "M%s %sa%s %s 0 1 0 %s 0a%s %s 0 1 0 %s 0z" % (f(cx - r), f(cy), f(r), f(r), f(2 * r), f(r), f(r), f(-2 * r))

def rect(a):
    x, y = float(a.get("x", 0)), float(a.get("y", 0))
    w, h = float(a["width"]), float(a["height"])
    rx = float(a.get("rx", a.get("ry", 0))); ry = float(a.get("ry", a.get("rx", 0)))
    rx, ry = min(rx, w / 2), min(ry, h / 2)
    if rx == 0 and ry == 0:
        return "M%s %sh%sv%sh%sz" % (f(x), f(y), f(w), f(h), f(-w))
    return ("M%s %sh%sa%s %s 0 0 1 %s %sv%sa%s %s 0 0 1 %s %sh%sa%s %s 0 0 1 %s %sv%sa%s %s 0 0 1 %s %sz" % (
        f(x + rx), f(y), f(w - 2 * rx), f(rx), f(ry), f(rx), f(ry), f(h - 2 * ry), f(rx), f(ry), f(-rx), f(ry),
        f(-(w - 2 * rx)), f(rx), f(ry), f(-rx), f(-ry), f(-(h - 2 * ry)), f(rx), f(ry), f(rx), f(-ry)))

NUM = r"-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?"

def absolute_start(d):
    """Mỗi <path> bắt đầu bằng 'm' được hiểu là tuyệt đối; khi ghép nhiều path thành một chuỗi
    thì phải đổi thành 'M x y' + 'l ...' để không bị tính tương đối theo path đứng trước."""
    m = re.match(r"^\s*m\s*(%s)[\s,]*(%s)(.*)$" % (NUM, NUM), d, re.S)
    if not m:
        return d
    rest = m.group(3).lstrip(" ,")
    if rest and (rest[0].isdigit() or rest[0] in "-."):
        rest = "l" + rest
    return "M%s %s%s" % (m.group(1), m.group(2), rest)

def convert(svg):
    root = ET.fromstring(svg)
    out = []
    for el in root.iter():
        tag = el.tag.split("}")[-1]; a = el.attrib
        if tag == "path": out.append(absolute_start(a["d"]))
        elif tag == "circle": out.append(circle(a["cx"], a["cy"], a["r"]))
        elif tag == "ellipse":
            cx, cy, rx, ry = (float(a[k]) for k in ("cx", "cy", "rx", "ry"))
            out.append("M%s %sa%s %s 0 1 0 %s 0a%s %s 0 1 0 %s 0z" % (f(cx - rx), f(cy), f(rx), f(ry), f(2 * rx), f(rx), f(ry), f(-2 * rx)))
        elif tag == "rect": out.append(rect(a))
        elif tag == "line": out.append("M%s %sL%s %s" % (a["x1"], a["y1"], a["x2"], a["y2"]))
        elif tag in ("polyline", "polygon"):
            pts = re.split(r"[\s,]+", a["points"].strip())
            d = "M" + " L".join("%s %s" % (pts[i], pts[i + 1]) for i in range(0, len(pts), 2))
            out.append(d + ("z" if tag == "polygon" else ""))
        elif tag not in ("svg",): raise SystemExit("unsupported element: " + tag)
    return " ".join(out)

# Icon khong con trong kho Lucide hien tai - giu path goc (ISC).
EXTRA = {
    # Ngôi nhà đặc có khoét cửa, dùng cho tab Trang chủ đang chọn (tự vẽ theo lưới 24x24 của Lucide).
    "house-filled": "M3 10.3 12 3l9 7.3V20a1 1 0 0 1-1 1h-5v-6.5H9V21H4a1 1 0 0 1-1-1z",
    "triangle-alert": "m21.73 18-8-14a2 2 0 0 0-3.48 0l-8 14A2 2 0 0 0 4 21h16a2 2 0 0 0 1.73-3 M12 9v4 M12 17h.01",
}

def main():
    dest = pathlib.Path(__file__).resolve().parent.parent / "qml" / "components" / "Icons.qml"
    lines = []
    for name in ICONS:
        req = urllib.request.Request(BASE % name, headers={"User-Agent": "icon-fetch"})
        try:
            svg = urllib.request.urlopen(req, timeout=30).read().decode("utf-8")
        except Exception as e:
            print("MISSING", name, e); continue
        lines.append('        "%s": "%s"' % (name, convert(svg)))
        print("ok", name)
    for name, d in EXTRA.items():
        lines.append('        "%s": "%s"' % (name, absolute_start(d)))
    dest.write_text(
        "// Sinh tu dong boi tools/gen_icons.py - nguon: Lucide Icons (giay phep ISC, https://lucide.dev)\n"
        "pragma Singleton\nimport QtQuick\n\nQtObject {\n    readonly property var paths: ({\n"
        + ",\n".join(lines) + "\n    })\n}\n", encoding="utf-8")
    print("wrote", dest, len(lines), "icons")

main()
