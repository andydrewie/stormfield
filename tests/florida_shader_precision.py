"""Exercise the Florida waterspout before its color reaches the compositor.

Requires Python Playwright and Chromium (system Chromium or `playwright install chromium`).
Run `python tests/florida_shader_precision.py` from the repository. An optional first
argument selects a different surface.glsl for regression comparisons.
"""

import os
import shutil
import sys
from pathlib import Path

from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from build import render_scene

SURFACE = ROOT / "src/florida/surface.glsl"

# A software renderer may clamp or fold invalid operations instead of producing NaN.
# Record undefined pow inputs at their source as well as nonfinite shader outputs.
PROBE = """
bool crossedLimit=false;
bool invalidPower=false;
float precisionCos(float angle) {
    float c=cos(angle);
    if(c<=-0.99999976) {
        crossedLimit=true;
        return -1.00000012;  // One float32 ULP below -1.
    }
    return c;
}
float precisionPow(float base,float exponent) {
    if(base<0.) invalidPower=true;
    return pow(base,exponent);
}
#define cos precisionCos
#define pow precisionPow
"""
RESULT = """
    // Center the test lens directly on the developed funnel, independently of the tour.
    vec3 eye=vec3(0.,2.,0.);
    vec2 center=track(18.);
    vec3 look=normalize(vec3(center.x,106.,center.y)-eye);
    vec3 right=normalize(cross(vec3(0.,1.,0.),look));
    vec3 upAxis=cross(look,right);
    rd=normalize(look+(right*screen.x*aspect+upAxis*screen.y)*lens);
    crossedLimit=false;
    invalidPower=false;
    vec4 v=tornado(eye,rd,18.);
    bool invalid=invalidPower || any(isnan(v)) || any(isinf(v));
    bool body=v.a>.05;
    pixel=vec4(float(invalid),float(body),float(body && crossedLimit),1.);
    return;
"""


def diagnostic_page(surface):
    page = render_scene("florida")
    original = SURFACE.read_text()
    call = "vec4 v=tornado(ro,rd,t);"
    if page.count(original) != 1 or page.count(call) != 1:
        raise RuntimeError("The Florida surface pass changed. Update the diagnostic hook.")
    return page.replace(original, PROBE + surface + "\n#undef pow\n#undef cos\n").replace(call, RESULT)


# Read the just-drawn WebGL color attachment before the browser presents it.
READ_FRAME = """() => {
    time=18;
    setPlaying(false);
    for (const render of window.testFrames.splice(0)) render(100);
    const width=gl.drawingBufferWidth, height=gl.drawingBufferHeight;
    const rgba=new Uint8Array(width*height*4);
    gl.readPixels(0,0,width,height,gl.RGBA,gl.UNSIGNED_BYTE,rgba);
    let invalid=0, body=0, perturbed=0;
    for (let i=0; i<rgba.length; i+=4) {
        invalid+=Number(rgba[i]>0);
        body+=Number(rgba[i+1]>127);
        perturbed+=Number(rgba[i+2]>127);
    }
    return {invalid,body,perturbed,error:gl.getError()};
}"""


def main():
    path = Path(sys.argv[1]) if len(sys.argv) > 1 else SURFACE
    page_source = diagnostic_page(path.read_text())
    start = "let zoom = 1, targetZoom = 1,"
    if page_source.count(start) != 1:
        raise RuntimeError("Cannot set the initial camera zoom for this test.")
    failures = []
    with sync_playwright() as playwright:
        browser = playwright.chromium.launch(
            executable_path=os.environ.get("CHROMIUM_EXECUTABLE") or shutil.which("chromium"),
            args=["--use-angle=swiftshader", "--enable-unsafe-swiftshader"],
        )
        for zoom in (0.68, 1.9, 3.5):
            page = browser.new_page(viewport={"width": 620, "height": 490})
            # Suppress animation between draw and readback. All production shader
            # compilation, noise initialization and render-target bindings still run.
            page.add_init_script("window.testFrames=[]; requestAnimationFrame=f=>testFrames.push(f)")
            page.route("**/*", lambda route: route.fulfill(
                body=page_source.replace(start, f"let zoom = {zoom}, targetZoom = {zoom},"),
                content_type="text/html",
            ))
            page.goto("http://stormfield.test/")
            if page.locator(".fallback").count():
                raise RuntimeError(page.locator(".fallback").inner_text())
            result = page.evaluate(READ_FRAME)
            print(f"{zoom}x {result}", flush=True)
            if result["error"] or result["invalid"] or not result["body"] or not result["perturbed"]:
                failures.append((zoom, result))
            page.close()
        browser.close()
    if failures:
        raise SystemExit(f"Florida precision regression or missing probe coverage: {failures}")


if __name__ == "__main__":
    main()
