"""Build Connection 2.9.10-preview conversation files offline. Requires Python 3.10+."""
import argparse
import hashlib
import tempfile
import itertools
import json
from pathlib import Path
import re
import sys
import unicodedata

TIERS = ("Greetings", "Get to Know", "Friendly", "Flirty", "Relationship", "In Love", "Soulmates")
TOPICS = ("music", "food", "sports", "cars", "travel", "movies")
PERSONALITIES = ("outgoing", "reserved", "competitive", "creative", "relaxed")
TONES = ("warm", "blunt", "unsure", "curious", "playful", "personal")
CONDITIONS = {"personality": PERSONALITIES, "favorite": TOPICS, "minTier": TIERS}
KEY = r"[a-z][a-z0-9_]{0,11}"
LIMIT = 128 * 1024  # Per JSON source file.


def check(ok, message):
    if not ok:
        raise ValueError(message)


def unique(pairs):
    obj = {}
    for key, value in pairs:
        check(key not in obj, f"Repeated JSON key {key!r}")
        obj[key] = value
    return obj


def fields(obj, path, required, optional=""):
    check(type(obj) is dict, f"{path} must be an object")
    must = set(required.split())
    for key in sorted(must - obj.keys()):
        raise ValueError(f"{path} is missing {key!r}")
    for key in sorted(obj.keys() - must - set(optional.split())):
        raise ValueError(f"{path} has unknown field {key!r}")


def slug(s, path):
    check(type(s) is str and re.fullmatch(KEY, s), f"{path} needs a short ID e.g. close_up")


def line(s, path, limit=255):
    check(type(s) is str and 0 < len(s) <= limit and s == s.strip(),
          f"{path} needs 1 to {limit} characters without padding")
    check(not any(unicodedata.category(ch) in ("Cc", "Cs", "Zl", "Zp") or
                  (unicodedata.category(ch) == "Cf" and ch != "\u200d") for ch in s),
          f"{path} contains a control character or invalid Unicode")


def conditions(obj, path):
    fields(obj, path, "", " ".join(CONDITIONS))
    for key, value in obj.items():
        check(value in CONDITIONS[key], f"{path}.{key} must be one of {', '.join(CONDITIONS[key])}")


def eligible(rule, profile):
    return all(TIERS.index(profile["tier"]) >= TIERS.index(v) if k == "minTier" else profile[k] == v
               for k, v in rule.items())


def validate(pack):
    fields(pack, "topic", "schema id revision player title topic partner open turns wrap incoming call")
    check(type(pack["schema"]) is int and pack["schema"] == 1, "Expected schema 1")
    check(type(pack["revision"]) is int and 1 <= pack["revision"] <= 9999, "revision must be 1 to 9999")
    check(type(pack["id"]) is str and re.fullmatch(KEY + r"\." + KEY, pack["id"]),
          "id must be two short IDs e.g. boardwalk.spin")
    check(not pack["id"].startswith("outing."),
          "The outing. prefix is reserved for confirmed shared moments. Choose another prefix.")
    check(pack["player"] == "Jason", "The player must be Jason")
    check(pack["topic"] in TOPICS, "Unknown topic tag")
    line(pack["title"], "title", 36)
    conditions(pack["partner"], "partner")
    check("minTier" in pack["partner"], "Choose a tier in partner.minTier")
    line(pack["incoming"], "incoming")
    line(pack["call"], "call")
    turns = pack["turns"]
    check(type(turns) is dict and 1 <= len(turns) <= 24, "Write 1 to 24 turns")
    for key in ("open", "wrap"):
        row = pack[key]
        fields(row, key, "say reply next" if key == "open" else "say reply")
        for speaker in ("say", "reply"):
            line(row[speaker], f"{key}.{speaker}")
    slug(pack["open"]["next"], "open.next")
    for name, rows in turns.items():
        slug(name, "Turn name")
        check(name != "open", "'open' is reserved for the first exchange")
        check(type(rows) is list and 1 <= len(rows) <= 6, f"{name} needs 1 to 6 replies")
        names, labels = set(), {pack["wrap"]["say"]}
        for i, row in enumerate(rows, start=1):
            path = f"{name} response {i}"
            fields(row, path, "id tone say reply", "next when effect")
            slug(row["id"], f"{path}.id")
            check(row["id"] not in names | {"wrap"}, f"{path} has duplicate or reserved id {row['id']!r}")
            names.add(row["id"])
            check(row["tone"] in TONES, f"{path}.tone must be one of {', '.join(TONES)}")
            for speaker in ("say", "reply"):
                line(row[speaker], f"{path}.{speaker}")
            check(row["say"] not in labels, f"{path} repeats a choice label")
            labels.add(row["say"])
            conditions(row.get("when", {}), f"{path}.when")
            check(row.get("effect", "neutral") in ("positive", "negative", "neutral"),
                  f"{path}.effect must be positive, neutral or negative")
            if "next" in row:
                slug(row["next"], f"{path}.next")
                check("effect" not in row, f"{path} cannot score before the ending")

    # Structural validation is independent of enabled conditions.
    def walk(node, seen):
        check(node in turns, f"Unknown destination {node!r}")
        check(node not in seen, f"Cycle at turn {node}")
        check(len(seen) < 3, f"{node} exceeds four exchanges including the opener")
        for row in turns[node]:
            if "next" in row:
                walk(row["next"], seen + [node])
    walk(pack["open"]["next"], [])

    # A reachable turn must offer a real answer even after filtering.
    reached = set()
    def explore(node, profile):
        options = [r for r in turns[node] if eligible(r.get("when", {}), profile)]
        check(options, f"{node} has no available answers for {profile}")
        for row in options:
            reached.add((node, row["id"]))
            if "next" in row:
                explore(row["next"], profile)
    for values in itertools.product(*CONDITIONS.values()):
        profile = dict(zip(("personality", "favorite", "tier"), values))
        if profile["tier"] == pack["partner"]["minTier"] and eligible(pack["partner"], profile):
            explore(pack["open"]["next"], profile)
    for node, rows in turns.items():
        for row in rows:
            check((node, row["id"]) in reached, f"Unreachable answer {node}.{row['id']}")
    return pack


def read(path):
    check(path.stat().st_size <= LIMIT, f"{path} exceeds 128 KiB")
    try:
        return validate(json.loads(path.read_text(encoding="utf-8-sig"), object_pairs_hook=unique))
    except (ValueError, RecursionError) as exc:
        raise ValueError(f"{path}: {exc}") from exc


def fingerprint(pack):
    data = json.dumps(pack, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(data.encode("utf-8")).hexdigest()[:16]


def literal(value):
    # No expressions or raw snippets. Controls and surrogates were rejected.
    if isinstance(value, str):
        return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'
    if type(value) is int:
        return str(value)
    if type(value) is list:
        return "{" + ",".join(map(literal, value)) + "}"
    if type(value) is dict:
        return "{" + ",".join("[" + literal(k) + "]=" + literal(value[k]) for k in sorted(value)) + "}"
    raise ValueError("Unsupported data type")


HERE = Path(__file__).resolve().parent
BASE = HERE.parent / "scripts" / "lib"
READER = "connection_texts.luau"
PACK = "connection_packs.luau"
REFERENCE = "Shared-moments.json"
READER_HASH = "b26309b14ed14321d41ca395bcf82fbea173ebfc8cab8dd0729af0aa5f3f719f"
PACK_HASH = "8db7e50967088790e9513b1a514e8af1840f290b72811e566a1b08630736a781"
STOCK = {f"tide.{code}{index:02d}": rank
         for rank, code in enumerate("gkflris", 1) for index in range(1, 11)}


def digest(data):
    return hashlib.sha256(data).hexdigest()


def catalog(folder):
    check(folder.is_dir(), f"Missing topics folder {folder}")
    entries, stamps, titles = {}, set(), set()
    counts = [0] * len(TIERS)
    for path in sorted(folder.iterdir()):
        if path.suffix.lower() != ".json":
            continue
        p = read(path)
        name = p["id"]
        rank = TIERS.index(p["partner"]["minTier"]) + 1
        check(name not in entries, f"{path.name} repeats topic ID {name}. Keep only one copy.")
        if name.startswith("tide."):
            check(STOCK.get(name) == rank, f"{path.name} must keep its original tide ID and tier")
        title = (rank, p["title"].casefold())
        check(title not in titles, f"{path.name} repeats a title in its tier")
        titles.add(title)
        obj = dict(p, rank=rank)
        stamp = fingerprint(obj)
        check(stamp not in stamps, f"{path.name} repeats a content stamp")
        stamps.add(stamp)
        entries[name] = dict(obj, stamp=stamp)
        counts[rank - 1] += 1

    missing = STOCK.keys() - entries.keys()
    check(not missing, "Restore missing original ID(s): " + ", ".join(sorted(missing)))
    # Every profile needs at least one playable topic in its tier.
    for i, level in enumerate(TIERS, 1):
        rules = [p["partner"] for p in entries.values() if p["rank"] == i]
        for person, favorite in itertools.product(PERSONALITIES, TOPICS):
            profile = dict(tier=level, personality=person, favorite=favorite)
            check(any(eligible(rule, profile) for rule in rules), f"No topic available for {profile}")
    header = "-- Offline review edition. Compile only from local reviewed sources.\nreturn "
    data = (header + literal(dict(format=1, edition="tide1", topics=entries)) + "\n").encode("utf-8")
    check(len(data) < 262144, f"Compiled catalog is {len(data)} bytes. Reduce it below 262144.")
    return data, counts


def reader(base, counts):
    # Only transform the exact release reader. Never patch an already modified one.
    data = (base / READER).read_bytes()
    check(digest(data) == READER_HASH,
          "Reader mismatch. Use the original 2.9.10-preview scripts/lib with LF line endings.")
    if sum(counts) == 70:
        return data
    s = data.decode("utf-8")
    total = sum(counts)
    tally = ",".join(map(str, counts))
    changes = [
        ('data.edition=="tide1" then 70 else 32', f'data.edition=="tide1" then {total} else 32'),
        ("local ready=#ordered==70", f"local ready=#ordered=={total}"),
        ("for _,n in ipairs(tally) do if n~=10 then ready=false end end",
         f"local expected={{{tally}}}\n  for i,n in ipairs(tally) do if n~=expected[i] then ready=false end end"),
    ]
    for old, new in changes:
        check(s.count(old) == 1, "Reader layout mismatch")
        s = s.replace(old, new)
    return s.encode("utf-8")


def build(source, base):
    data, counts = catalog(source)
    return {PACK: data, READER: reader(base, counts)}, counts


def export_moments(base):
    """Extract the released conversations as data, without loading Luau or reading any saves."""
    # These exact text layouts belong to this release. Check both files first.
    src = reader(base, [10] * len(TIERS)).decode("utf-8")
    stock = (base / PACK).read_bytes()
    check(digest(stock) == PACK_HASH, "Catalog mismatch. Use the original 2.9.10-preview scripts/lib.")
    stamps = {stamp: name for name, stamp in re.findall(
        r'\["(tide\.[a-z]\d\d)"\]=\{.*?\["stamp"\]="([0-9a-f]{16})"', stock.decode("utf-8"))}
    check(set(stamps.values()) == set(STOCK), "Incomplete stock ID map")

    def strings(block):
        return [json.loads(v) for v in re.findall(r'"(?:[^"\\]|\\.)*"', block)]

    catalog = src.split(" local Moments=(function()", 1)[1].split("\n  return M\n", 1)[0]
    voices = strings(catalog.split("local voices=", 1)[1].splitlines()[0])
    neutral = set(re.findall(r"(\w+)=true", catalog.split("local sensitive=", 1)[1].splitlines()[0]))
    moments = []
    for block in re.findall(r"(?ms)^  add\((.*?)\)$", catalog):
        words = strings(block)
        check(len(words) == 18, "Unexpected moment layout")
        kind, title, opener = words[:3]
        answers = {}
        for i, choice in enumerate(("ask", "short", "soft", "follow", "close")):
            answers[choice] = {"say": words[8 + 2*i], "reply": words[9 + 2*i]}
        answers["ask"]["next"] = "detail"
        if kind not in neutral:
            answers["short"]["effect"] = answers["follow"]["effect"] = "positive"
        moments.append({"id": "outing." + kind, "title": title, "jasonOpener": opener,
                        "npcOpenerOrReply": dict(zip(voices, words[3:8])),
                        "recall": {k: answers[k] for k in ("ask", "short", "soft")},
                        "detail": {k: answers[k] for k in ("follow", "close")}})

    # Convert the reader's literal, stamp-indexed table to a JSON object.
    voice_map = src.split(" local callbackVoices=", 1)[1].split(" local callbackLines=", 1)[0]
    positions = {name: int(n) - 1 for name, n in re.findall(r'\["(\w+)"\]=(\d+)', voice_map)}
    check(set(positions) == set(voices) == set(PERSONALITIES), "Incomplete voice map")
    data = src.split(" local callbackLines=", 1)[1].split("\n -- Up to two verified successes", 1)[0]
    data = re.sub(r'\["([^"]+)"\]=', r'"\1":', data)
    rules = json.loads(re.sub(r':\{(".*?")\}', r':[\1]', data), object_pairs_hook=unique)
    callbacks = []
    for current, sources in rules.items():
        for earlier, endings in sources.items():
            for ending, lines in endings.items():
                callbacks.append({"earlier": stamps[earlier], "current": stamps[current], "ending": ending,
                                  "lines": {voice: lines[i] for voice, i in positions.items()}})
    check(len(moments) == 26 and len(callbacks) == 22, "Incomplete reference")
    reference = {"release": "2.9.10-preview", "referenceOnly": True,
                 "notes": ["Keep this reference outside Topics. The builder accepts authored topic files only.",
                           "An asterisk matches any successful ending of that exact pair of stock stories."],
                 "moments": moments, "callbacks": callbacks}
    return (json.dumps(reference, ensure_ascii=False, indent=2) + "\n").encode("utf-8")


def write_output(outputs, parent, *, reference=False):
    # Keep each build or writing reference separate from all previous outputs.
    out = parent / "Build"
    index = 1
    while out.exists() or out.is_symlink():
        index += 1
        out = parent / f"Build-{index}"
    with tempfile.TemporaryDirectory(dir=parent) as tmp:
        dest = Path(tmp) / "payload"
        lib = dest if reference else dest / "scripts" / "lib"
        lib.mkdir(parents=True)
        for name, data in outputs.items():
            (lib / name).write_bytes(data)
        dest.rename(out)
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", type=Path, default=BASE,
                        help="Pristine 2.9.10-preview scripts/lib folder in a local release copy")
    action = parser.add_mutually_exclusive_group()
    action.add_argument("--check", action="store_true", help="Validate only, without writing files")
    action.add_argument("--export-moments", action="store_true",
                        help="Export the stock shared moments and memory callbacks for reading only")
    args = parser.parse_args()
    try:
        if args.export_moments:
            out = write_output({REFERENCE: export_moments(args.base)}, HERE, reference=True)
            print(f"Wrote {out.name}/{REFERENCE} for reference. Keep it outside Topics and the game.")
            return
        files, counts = build(HERE / "Topics", args.base)
        print(f"Validated {sum(counts)} topics, {len(files[PACK])} bytes.")
        print(" | ".join(f"{tier} {n}" for tier, n in zip(TIERS, counts)))
        print("Original catalog." if digest(files[PACK]) == PACK_HASH else "Custom catalog.")
        if not args.check:
            out = write_output(files, HERE)
            print(f"Built {out.name}/scripts/lib. Copy both files together after backing up.")
    except (ValueError, OSError, RecursionError) as exc:
        sys.exit(f"Stopped. {exc}")


if __name__ == "__main__":
    main()
