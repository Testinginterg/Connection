"""Patch a separate OStimGTA 6.0.0 source copy before building the ASI.

Run python patch_speed.py PATH_TO_SOURCE_COPY. The script changes source
only. It does not install the plugin or edit your current game settings.
"""
import argparse
from pathlib import Path
import re


def replace_once(src, old, new):
    if src.count(old) != 1:
        raise ValueError("Unexpected OStimGTA source near " + old[:52])
    return src.replace(old, new)


def after(src, pattern, line):
    hits = list(re.finditer(pattern, src, re.M))
    if len(hits) != 1:
        raise ValueError("Expected one declaration matching " + pattern)
    end = hits[0].end()
    return src[:end] + "\n" + line + src[end:]


def patch(root):
    src = Path(root) / "src"
    conf = src / "config.h"
    thread = src / "ostim_thread.h"
    hook = src / "external_api_engine.inc"
    c, t = (p.read_text(encoding="utf8") for p in (conf, thread))
    if "animationSpeedMultiplier" in c or "animationSpeedMultiplier_" in t:
        raise ValueError("This copy already has a speed setting")
    c = after(c, r'^ +bool +resetPositionOnEnd +=.*$', '    float animationSpeedMultiplier = 1.0f;')
    c = after(c, r'^ +resetPositionOnEnd += def.resetPositionOnEnd;.*$',
              '        animationSpeedMultiplier = def.animationSpeedMultiplier;')
    c = after(c, r'^ +else if \(key == "RESETPOSITIONONEND"\).*$',
              '                else if (key == "ANIMATIONSPEEDMULTIPLIER") animationSpeedMultiplier = parseFloat(val, animationSpeedMultiplier, 0.50f, 1.50f);')
    c = after(c, r'^ +f << "resetPositionOnEnd=".*$',
              r'        f << "animationSpeedMultiplier=" << animationSpeedMultiplier << "\n";')
    t = after(t, r'^ +bool +autoSpeedControl_ += true;.*$', '    float animationSpeedMultiplier_ = 1.0f;')
    t = after(t, r'^ +autoSpeedControl_ += cfg.autoSpeedControl;.*$',
              '        animationSpeedMultiplier_ = std::clamp(cfg.animationSpeedMultiplier, 0.50f, 1.50f);')
    start = t.index("float currentPlaybackSpeed() const {")
    end = t.index("\n    }", start)
    speed = replace_once(t[start:end], "return 1.0f;", "return animationSpeedMultiplier_;")
    speed = replace_once(speed, "return base;", "return std::clamp(base * animationSpeedMultiplier_, 0.1f, 4.0f);")
    t = t[:start] + speed + t[end:]
    results = {conf: c, thread: t}
    # Connection's optional social extension ends a gesture after four
    # seconds of content. Keep the API's elapsed seconds in real time.
    if "bool isSocial() const" in t:
        h = hook.read_text(encoding="utf8")
        h = replace_once(h, "g_thread.sceneElapsedSec()<4.0f", "g_thread.socialContentSec()<4.0f")
        results[hook] = h
        results[thread] = after(t, r'^ +float sceneElapsedSec\(\) const.*$',
                                '    float socialContentSec() const { return sceneElapsedSec_ * animationSpeedMultiplier_; }')
    for path, code in results.items():
        path.write_bytes(code.encode("utf8"))
    return results


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("source_copy", type=Path)
    for changed in patch(cli.parse_args().source_copy):
        print("Patched", changed)
