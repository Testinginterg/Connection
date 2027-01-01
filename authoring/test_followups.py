import json
import unittest

try:
    from . import compile_followups as builder
except ImportError:
    import compile_followups as builder


class FollowupPack(unittest.TestCase):
    def setUp(self):
        self.data = json.loads(builder.SOURCE.read_bytes())

    def test_reproducible(self):
        reader = builder.READER.read_bytes().decode()
        rendered = builder.render(reader, builder.SOURCE.read_bytes())
        self.assertEqual(reader, rendered)
        self.assertEqual(rendered, builder.render(reader, json.dumps(self.data, sort_keys=True).encode()))

    def test_substitution_budget_and_escaping(self):
        self.data["moods"]["neutral"]["ask"][0] = "A" * 255
        self.data["actions"]["kiss"]["title"] = 'A "quote" and a backslash \\'
        text = builder.compile_block(json.dumps(self.data).encode())
        self.assertIn(json.dumps(self.data["actions"]["kiss"]["title"]), text)
        self.data["moods"]["positive"]["reaction"]["reserved"] = "{detail} " + "A" * 120
        with self.assertRaisesRegex(ValueError, "Over 255"):
            builder.validate(self.data)

    def test_home(self):
        text = builder.preview(builder.SOURCE.read_bytes(), place="your place")
        incoming, outgoing = text.split("If Jason texts first")
        self.assertIn("your place", incoming)
        self.assertIn("my place", outgoing)
        self.assertNotIn("your place", outgoing)

    def test_preview(self):
        data = builder.SOURCE.read_bytes()
        output = builder.preview(data, "kiss", "mixed", "reserved", "that quiet spot")
        self.assertIn("that quiet spot", output)
        self.assertIn(self.data["moods"]["mixed"]["reaction"]["reserved"], output)
        self.assertNotIn("If they text first", output)
        self.assertIn("If they text first", builder.preview(data))
        self.assertNotIn("{memory}", output)
        with self.assertRaises(ValueError):
            builder.preview(data, place="é"*49)

    def test_error_cases(self):
        for mutate in [
            lambda p: p["actions"].pop("other"),
            lambda p: p["moods"]["mixed"]["reaction"].pop("outgoing"),
            lambda p: p["openers"].append("{place} {place}"),
            lambda p: p["moods"]["negative"].update(ask=["only one line"]),
            lambda p: p["moods"]["neutral"].update(short=["oops\n", "fine"]),
            lambda p: p["moods"]["positive"].update(effect="positive"),
            lambda p: p.update(incoming="{memory} {place} {reply} {actor}"),
            lambda p: p.update(schema=True),
        ]:
            data = json.loads(builder.SOURCE.read_bytes())
            mutate(data)
            with self.assertRaises(ValueError):
                builder.validate(data)
        with self.assertRaises(ValueError):
            builder.compile_block(b'{"schema":1,"schema":1}')
        with self.assertRaises(ValueError):
            builder.render("wrong reader", builder.SOURCE.read_bytes())


if __name__ == "__main__":
    unittest.main()
