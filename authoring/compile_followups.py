"""Compile the encounter dialogue data without evaluating code or reading saves."""
import argparse
import hashlib
import json
import re
import unicodedata
from pathlib import Path

HERE = Path(__file__).resolve().parent
SOURCE = HERE / "Encounter-followups.json"
READER = HERE.parent / "scripts/lib/connection_texts.luau"
START = "  -- BEGIN GENERATED ENCOUNTER LINES"
END = "  -- END GENERATED ENCOUNTER LINES"
ACTIONS = "cuddle kiss embrace hold_hands dance massage teasing oral manual feet anal vaginal climax cling guide lead other"
MOODS = "positive mixed negative neutral"
VOICES = "outgoing reserved creative competitive relaxed"
PAIRS = "ask short space follow close wrap"


def unique(items):
    result = dict(items)
    if len(result) != len(items):
        raise ValueError("Duplicate JSON field")
    return result


def keys(obj, fields):
    if type(obj) is not dict or set(obj) != set(fields.split()):
        raise ValueError(f"Expected exactly these fields: {fields}")


def line(value, tokens="", limit=255):
    if (not isinstance(value, str) or not value or value != value.strip() or len(value) > limit
            or any(unicodedata.category(c)[0] == "C" or c in "\u2028\u2029" for c in value)):
        raise ValueError(f"Expected one clean line of 1 to {limit} characters: {value!r}")
    names = re.findall(r"\{([a-z]+)\}", value)
    rest = re.sub(r"\{[a-z]+\}", "", value)
    if sorted(names) != sorted(tokens.split()) or "{" in rest or "}" in rest:
        raise ValueError(f"Wrong placeholders in {value!r}")


def validate(pack):
    keys(pack, "schema openers incoming actions moods")
    if type(pack["schema"]) is not int or pack["schema"] != 1:
        raise ValueError("Expected schema 1")
    openers = pack["openers"]
    if type(openers) is not list or not 1 <= len(openers) <= 12:
        raise ValueError("Provide 1 to 12 openers")
    for opener in openers:
        line(opener, "memory place")
    line(pack["incoming"], "memory place reply")
    keys(pack["actions"], ACTIONS)
    keys(pack["moods"], MOODS)
    for a in pack["actions"].values():
        keys(a, "title memory detail")
        line(a["title"], limit=40)
        line(a["memory"], limit=60)
        line(a["detail"])
    for mood, group in pack["moods"].items():
        keys(group, "reaction " + PAIRS)
        keys(group["reaction"], VOICES)
        for turn in PAIRS.split():
            pair = group[turn]
            if type(pair) is not list or len(pair) != 2:
                raise ValueError(f"Expected [Jason, NPC] in {mood}.{turn}")
            for text in pair:
                line(text)
        for response in group["reaction"].values():
            line(response, "detail" if mood == "positive" else "")
            for a in pack["actions"].values():
                args = dict(memory=a["memory"], place="X"*96, reply=response.format(detail=a["detail"]))
                for template in [*openers, pack["incoming"]]:
                    if len(template.format(**args)) > 255:
                        raise ValueError(f"Over 255 characters with a long place name: {template} / {response} / {a['title']}")
    return pack


def literal(obj):
    if type(obj) is dict:
        return "{" + ",".join(f"[{literal(k)}]={literal(obj[k])}" for k in sorted(obj)) + "}"
    if type(obj) is list:
        return "{" + ",".join(map(literal, obj)) + "}"
    if type(obj) is str:
        return json.dumps(obj, ensure_ascii=False)
    raise ValueError("Only text, lists, and records belong in the embedded data")


def compile_block(source):
    if len(source) > 65536:
        raise ValueError("Pack exceeds 64 KiB")
    pack = validate(json.loads(source.decode("utf-8-sig"), object_pairs_hook=unique))
    pack.pop("schema")
    stamp = hashlib.sha256(literal(pack).encode()).hexdigest()[:8]
    rows = [f'  local words={{edition="{stamp}",']
    for k in sorted(pack):
        rows.append(f"   {k}={literal(pack[k])},")
    return "\n".join([START, *rows, "  }", END])


def render(reader, source):
    if reader.count(START) != 1 or reader.count(END) != 1 or reader.index(START) >= reader.index(END):
        raise ValueError("Expected one generated encounter block in the reader")
    return reader.split(START)[0] + compile_block(source) + reader.split(END)[1]


def preview(source, action="dance", mood="positive", voice="creative", place="Paradise RV Park"):
    """Synthetic example only. The game selects the opener from the memory key."""
    line(place)
    if len(place.encode()) > 96:
        raise ValueError("Place exceeds 96 UTF-8 bytes")
    compile_block(source)
    pack = json.loads(source.decode("utf-8-sig"))
    a = pack["actions"][action]
    group = pack["moods"][mood]
    args = dict(place=place, memory=a["memory"], reply=group["reaction"][voice].format(detail=a["detail"]))
    result = [a["title"]]
    if mood in ("positive", "neutral"):
        result += ["If they text first", "NPC    " + pack["incoming"].format(**args), ""]
    if place == "your place":
        args["place"] = "my place"
    result += ["If Jason texts first"]
    result += ["Jason  " + opener.format(**args) for opener in pack["openers"]]
    result += ["NPC    " + args["reply"]]
    for key in PAIRS.split():
        left, right = group[key]
        result += ["", key, "Jason  " + left, "NPC    " + right]
    return "\n".join(result)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--pack", type=Path, default=SOURCE)
    parser.add_argument("--reader", type=Path, default=READER)
    mode = parser.add_mutually_exclusive_group(required=True)
    parser.add_argument("--action", choices=ACTIONS.split(), default="dance")
    parser.add_argument("--mood", choices=MOODS.split(), default="positive")
    parser.add_argument("--voice", choices=VOICES.split(), default="creative")
    parser.add_argument("--place", default="Paradise RV Park")
    mode.add_argument("--preview", action="store_true")
    mode.add_argument("--check", action="store_true")
    mode.add_argument("--out", type=Path, help="New copy of connection_texts.luau")
    args = parser.parse_args()
    if args.preview:
        print(preview(args.pack.read_bytes(), args.action, args.mood, args.voice, args.place))
        return
    original = args.reader.read_bytes()
    result = render(original.decode(), args.pack.read_bytes()).encode()
    if args.check:
        if original != result:
            parser.error("The embedded dialogue differs from this JSON pack")
    else:
        with args.out.open("xb") as stream:
            stream.write(result)
    print("PASS 17 actions, 4 moods, 5 voices, 255-character budget")


if __name__ == "__main__":
    main()
