"""Emit one independently loadable, procedural WebGL document per scene."""
from pathlib import Path
from src.picker import SCENES, decorate

root = Path(__file__).resolve().parent
source = root / "src"

def render_scene(key):
    page = decorate((source / "template.html").read_text(), key)
    scene = source / key
    for marker, filename in {
        "SKY": "sky.glsl", "SURFACE": "surface.glsl", "FINISH": "finish.glsl",
        "GRADE": "grade.glsl", "SKY_GRADE": "sky-grade.glsl", "FOREGROUND": "foreground.js"
    }.items():
        part = scene / filename
        source_text = part.read_text() if part.exists() else ""
        page = page.replace("/* " + marker + " */", source_text)
    draw = {
        "kansas": ("const vegetation=makeWheat(gl),chaff=makeChaff(gl);", "vegetation({...c,time});chaff(c,time);"),
        "colorado": ("const grass=makeRangeGrass(gl);", "grass({...c,time});"),
        "oklahoma": ("const wheat=makePorchWheat(gl);", "wheat({...c,time});"),
    }
    init, render = draw[key] if (scene / "foreground.js").exists() else ("", "")
    page = page.replace("/* FOREGROUND_INIT */", init)
    page = page.replace("/* FOREGROUND_DRAW */", render)
    return page

def pack(page):
    start = page.index("<script>")
    end = page.index("</script>", start)
    lines = [line.strip() for line in page[start:end].splitlines()
             if line.strip() and not line.lstrip().startswith("//")]
    return page[:start] + "\n".join(lines) + "\n" + page[end:]

if __name__ == "__main__":
    publish = root / "docs"
    for key in SCENES:
        if not (source / key / "surface.glsl").exists():
            raise FileNotFoundError(f"Missing scene source for {key}")
        dest = publish if key == "kansas" else publish / key
        dest.mkdir(parents=True, exist_ok=True)
        (dest / "index.html").write_text(pack(render_scene(key)))
