"""Offline regression checks for a clean authoring kit. Standard library only."""
import argparse
import json
from pathlib import Path
import shutil
import tempfile
import unittest

import build

BASE = build.BASE


class Tests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)
        self.src = self.folder / "Topics"
        shutil.copytree(build.HERE / "Topics", self.src)
        self.file = self.src / "tide.g01.json"
        self.example = build.HERE / "Examples" / "pier.ticket.json"

    def update(self, path, **fields):
        state = json.loads(path.read_bytes())
        state.update(fields)
        path.write_text(json.dumps(state), encoding="utf-8")

    def test_pristine(self):
        outputs, counts = build.build(self.src, BASE)
        self.assertEqual(counts, [10] * 7)
        self.assertEqual(build.digest(outputs[build.PACK]), build.PACK_HASH)
        for key in (build.PACK, build.READER):
            self.assertEqual(outputs[key], (BASE / key).read_bytes())
        first = build.write_output(outputs, self.folder)
        second = build.write_output(outputs, self.folder)
        self.assertNotEqual(first, second)
        for key in outputs:
            self.assertEqual((first / "scripts/lib" / key).read_bytes(), outputs[key])

    def test_rename_edit(self):
        renamed = self.file.rename(self.src / "Pastry shop.json")
        outputs, _ = build.build(self.src, BASE)
        self.assertEqual(build.digest(outputs[build.PACK]), build.PACK_HASH)
        self.update(renamed, title='Coffee and "guava"', revision=2, incoming="Save one for me!")
        changed, _ = build.build(self.src, BASE)
        self.assertEqual(changed[build.READER], outputs[build.READER])
        self.assertNotEqual(changed[build.PACK], outputs[build.PACK])
        self.assertIn(b'Coffee and \\"guava\\"', changed[build.PACK])
        self.assertIn(b'Save one for me!', changed[build.PACK])

    def test_extra(self):
        stock, _ = build.build(self.src, BASE)
        shutil.copy(self.example, self.src)
        out, counts = build.build(self.src, BASE)
        self.assertEqual(counts, [10, 10, 11, 10, 10, 10, 10])
        self.assertIn(b'["pier.ticket"]', out[build.PACK])
        # The extension does not rewrite the original 70 compiled records.
        original = stock[build.PACK].split(b'["topics"]={', 1)[1]
        self.assertTrue(out[build.PACK].endswith(original))
        self.assertIn(b'local ready=#ordered==71', out[build.READER])
        self.assertIn(b'then 71 else 32', out[build.READER])
        self.assertIn(b'local expected={10,10,11,10,10,10,10}', out[build.READER])
        self.assertIn(b'v.slot>70', out[build.READER])
        self.assertIn(b'#wheel~=70', out[build.READER])
        # Only catalog limits change. Shared moments and the rule tables are independent.
        mark = b' -- Successful closings only.'
        self.assertIn(mark, stock[build.READER])
        self.assertEqual(out[build.READER].split(mark, 1)[1], stock[build.READER].split(mark, 1)[1])
        (self.folder / build.READER).write_bytes(out[build.READER])
        with self.assertRaisesRegex(ValueError, 'Reader mismatch'):
            build.reader(self.folder, counts)

    def test_reserved_moments(self):
        extra = Path(shutil.copy(self.example, self.src))
        for name in ("outing.dance", "outing.future"):
            self.update(extra, id=name)
            with self.assertRaisesRegex(ValueError, r"outing\. prefix is reserved"):
                build.catalog(self.src)
        self.update(extra, id="pier.outing")
        self.assertIn(b'["pier.outing"]', build.catalog(self.src)[0])

    def test_reference(self):
        data = build.export_moments(BASE)
        self.assertEqual(data, (build.HERE / build.REFERENCE).read_bytes())
        doc = json.loads(data)
        self.assertTrue(doc["referenceOnly"])
        self.assertEqual(doc["release"], "2.9.18")
        moments = {m["id"]: m for m in doc["moments"]}
        self.assertEqual(len(moments), 26)
        self.assertEqual(len({line for m in moments.values()
                              for line in m["npcOpenerOrReply"].values()}), 130)
        for name, card in moments.items():
            self.assertTrue(name.startswith("outing."))
            self.assertEqual(set(card["npcOpenerOrReply"]), set(build.PERSONALITIES))
            self.assertEqual(card["recall"]["ask"]["next"], "detail")
            self.assertEqual(set(card["detail"]), {"follow", "close"})
        self.assertEqual(moments["outing.dance"]["detail"]["follow"]["effect"], "positive")
        for kind in ("scared", "declined", "separated"):
            self.assertNotIn("effect", moments["outing." + kind]["detail"]["follow"])
        self.assertEqual(len(doc["callbacks"]), 22)
        self.assertEqual(len({line for cb in doc["callbacks"] for line in cb["lines"].values()}), 110)
        for cb in doc["callbacks"]:
            self.assertLess(build.STOCK[cb["earlier"]], build.STOCK[cb["current"]])
            self.assertEqual(set(cb["lines"]), set(build.PERSONALITIES))
        coffee = next(cb for cb in doc["callbacks"] if cb["earlier"] == "tide.k01"
                      and cb["current"] == "tide.l02" and cb["ending"] == "unsure.warm")
        self.assertEqual(coffee["lines"]["reserved"], "Still smiling a little, actually. Hi, Mason.")
        first = build.write_output({build.REFERENCE: data}, self.folder, reference=True)
        self.assertEqual(list(first.iterdir()), [first / build.REFERENCE])
        self.assertEqual((first / build.REFERENCE).read_bytes(), data)
        self.assertEqual(build.write_output({}, self.folder).name, "Build-2")

    def test_mixed_reference_rejected(self):
        for name in (build.READER, build.PACK):
            shutil.copy(BASE / name, self.folder)
        for name in (build.READER, build.PACK):
            file = self.folder / name
            file.write_bytes(file.read_bytes() + b"\n")
            with self.assertRaisesRegex(ValueError, "mismatch"):
                build.export_moments(self.folder)
            shutil.copy(BASE / name, self.folder)

    def test_bad_source(self):
        original = self.file.read_bytes()
        for invalid in (b'{', b'{"a":1,"a":2}', b'[]'):
            self.file.write_bytes(invalid)
            with self.assertRaises(ValueError):
                build.catalog(self.src)
        self.file.write_bytes(original)
        for fields in (dict(incoming=""), dict(call="X" * 256), dict(topic="unknown"),
                       dict(partner={"minTier":"Friendly"}), dict(id="bad name")):
            self.update(self.file, **fields)
            with self.assertRaises(ValueError):
                build.catalog(self.src)
            self.file.write_bytes(original)
        shutil.copy(self.file, self.src / "copy.json")
        with self.assertRaisesRegex(ValueError, "repeats topic ID"):
            build.catalog(self.src)
        self.file.unlink()
        (self.src / "copy.json").unlink()
        with self.assertRaisesRegex(ValueError, "missing original"):
            build.catalog(self.src)

    def test_graph(self):
        for failure in ("cycle", "no_choice", "unreachable", "too_late"):
            p = json.loads(self.example.read_bytes())
            row = p["turns"]["sunset"][0]
            if failure == "cycle":
                del row["effect"]
                row["next"] = "ferry"
            elif failure == "no_choice":
                row["when"] = {"favorite":"music"}
            elif failure == "too_late":
                p["turns"]["ferry"][1]["when"] = {"minTier":"Soulmates"}
            else:
                p["turns"]["extra"] = [row]
            with self.assertRaises(ValueError, msg=failure):
                build.validate(p)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", type=Path, default=BASE)
    BASE = parser.parse_args().base
    unittest.main(argv=["test_build.py"], verbosity=2)
