"""Run isolated 2.9.20 regression cases against the extracted public scripts."""
from pathlib import Path
import argparse
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent / "scripts"


def read(name):
    return (HERE / name).read_text(encoding="utf-8-sig")


def section(text, start, end):
    pos = text.index(start)
    return text[pos:text.index(end, pos)]


def module(alias, body):
    return f"local {alias}=(function()\n{body}\nend)()\n"


def cases():
    main = read(ROOT / "connection.luau")

    def lib(name):
        return read(ROOT / "lib" / f"connection_{name}.luau")

    def part(tag):
        start = main.index(f"companion.{tag}=(function()")
        return main[start:main.index("\nend)()", start) + 7] + "\n"

    pair = section(main, "function companion.moment(", "function companion.recordInteraction(")
    pair += "".join(part(tag) for tag in ["give", "prompts", "reach", "touch"])
    yield "controls", read("controls.luau").replace("-- MODULES", pair)

    for label in ("walk", "native", "pair"):
        tests = read(label+"_tests.luau")
        if label == "native":
            tests = tests.replace("-- CAN_DIRECT", section(lib("hangout"), "local function canDirect(j,d)", "-- Validate again before dispatch."))
        yield label, read("controls.luau").split("-- MODULES")[0] + pair + tests

    passenger = read("passenger.luau").replace("-- @bonds", lib("bonds"))
    passenger = passenger.replace("-- @finish", section(
        main, "function companion.finish(", "local function endActivity("))
    passenger = passenger.replace("-- @remove", section(
        main, "function companion.removeContact(", "local function handle(fn,"))
    yield "passenger", module("C", lib("companion")) + module("H", lib("hangout")) + passenger

    parts = ["local modules={}", "local function require(k) return assert(modules[k],k) end"]
    for name in ["packs", "variants", "texts", "appearance", "core", "branches",
                 "progress", "feedback", "store", "memory"]:
        parts.extend([f"modules.connection_{name}=(function()", lib(name), "end)()"])
    modules = "\n".join(parts) + "\n"
    intro = section(main, "function companion.introduction(c,me)", "local function present(c)")
    yield "introductions", modules + module("B", lib("bonds")) + read("introductions.luau").replace("-- ADAPTER", intro)
    texts = read("text_test.luau").replace("-- RECORD INTERACTION", section(
        main, "function companion.recordInteraction(", "local function grade("))
    texts = texts.replace("-- DISPATCH", section(
        main, "local function dispatch(", '\ndo\n local ok,data,err=pcall(vise.storage.get,"connection_v1"'))
    yield "conversation", modules + texts
    # Reuse the same recipient, dialogue selection and delivery functions.
    helpers = texts[:texts.index("local function moment(")]
    yield "encounter", modules + module("B", lib("bonds")) + read("encounter.luau")
    yield "followups", modules + helpers + read("followups.luau")
    yield "memory_place", module("places",lib("places")) + 'local function require(k) assert(k=="connection_places");return places end\n' + module("R",lib("rendezvous")) + read("memory_place.luau")
    yield "capacity", modules + helpers + module("Legacy", read("legacy_store.luau")) + read("capacity.luau")
    save = section(main, "function Store.report(", "local function notify(")
    boot = section(main, 'do\n local ok,data,err=pcall(vise.storage.get,"connection_v1"', 'vise.events.on("phone_kit.call"')
    yield "startup", module("Store", lib("store")) + read("startup.luau").replace("-- RESTORE", boot)
    yield "wardrobe", "local coroutine=nil\n" + module("A", lib("appearance")) + read("wardrobe.luau")
    yield "attraction", modules + module("B", lib("bonds")) + read("attraction.luau")
    trial = section(main, "companion.trial=(function()", "local function snapshot()")
    bridge = section(main, "local function cancelInvite()", "local backend=")
    bridge += section(main, 'vise.events.on("connection.ostim.result"', "function gestures.check(")
    bridge += section(main, "local function stepInvite(", "-- No transcripts or unavailable topics.")
    yield "developer", modules + module("B", lib("bonds")) + read("dev_test.luau").replace("-- BRIDGE", bridge).replace("-- TRIAL", trial).replace("-- SAVE", save)
    yield "recovery", modules + helpers + read("save_fail.luau").replace("-- SAVE", save)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--luau", default="luau", help="Path to the Luau CLI")
    parser.add_argument("--node", default="node", help="Path to Node.js")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        for label, code in cases():
            path = Path(tmp) / (label + ".luau")
            path.write_bytes(code.encode())
            subprocess.run([args.luau, path], check=True, timeout=90)
    app = ROOT / "phone_kit/apps/connection/app.js"
    subprocess.run([args.node, HERE / "private_ui.cjs", app], check=True, timeout=30)
    subprocess.run([args.node, HERE / "private_test.cjs", app], check=True, timeout=30)
    subprocess.run([args.node, HERE / "settings_test.cjs", app], check=True, timeout=30)
    subprocess.run([args.node, HERE / "startup_test.cjs", app], check=True, timeout=30)
    subprocess.run([args.node, HERE / "library_test.cjs", app], check=True, timeout=30)
    print("PASS Connection 2.9.20 offline regressions")


if __name__ == "__main__":
    main()
