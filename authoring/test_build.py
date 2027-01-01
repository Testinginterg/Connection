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
        (self.folder / build.READER).write_bytes(out[build.READER])
        with self.assertRaisesRegex(ValueError, 'Reader mismatch'):
            build.reader(self.folder, counts)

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
