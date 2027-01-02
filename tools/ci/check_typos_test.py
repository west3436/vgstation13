#!/usr/bin/env python3
"""Tests of check_typos.py: python tools/ci/check_typos_test.py"""
import unittest

from check_typos import find


class CheckTyposTest(unittest.TestCase):
    def check(self, code, *expected):
        self.assertEqual(list(find(code)), list(expected), code)

    def test_negated_comparison(self):
        for condition in (
            "!x == y",
            "!confirm==\"Yes\"",
            "a || !tank.reagents.total_volume > 600",
            "!(x) <= y",
            "!alert(\"Sure?\", , \"Yes\", \"No\") == \"Yes\"",
            "!L[i].x?.y(1)[2] != 3",
            "!src::x >= 2",
            "! x < 2",
        ):
            self.check(f"\tif({condition})\n\t\treturn\n", ("negated-comparison", 1))

    def test_other_negations(self):
        for condition in (
            "x != y",
            "!(x == y)",
            "!x && y == z",
            "!x != !y",
            "!!x == y",
            "!(x in y) || a > b",
            "!x ? a : b > c",
            "!x.len",
        ):
            self.check(f"\tif({condition})\n\t\treturn\n")
        self.check("\tif(!x)\n\t\tworld << y\n")

    def test_strings_and_comments(self):
        self.check("\t// if(!x == y)\n\t/* !x == y\n\tspawn(5)\n\t*/\n")
        self.check("\tto_chat(user, \"<b>It's here! [x] [y]</b> [pick(\"!a\", 'b.ogg')]\")\n")
        self.check("\tvar/text = {\"Don't!\n\tx > y, !x > y\n\tspawn\n\t\"}\n")
        self.check("\tto_chat(user, \"It is [!x == y ? \"on\" : \"off\"].\")\n", ("negated-comparison", 1))

    def test_unindented_spawn(self):
        for spawn in ("spawn(5)", "spawn", "spawn( 0 )", "spawn(rand(1, 2) * (3 + x)) // Later", "if(x) spawn(5)", "spawn(5);"):
            self.check(f"/proc/test()\n\t{spawn}\n\tdelayed()\n", ("unindented-spawn", 2))
            self.check(f"/proc/test()\n\t{spawn}\n\n\t\t// Nothing but this\n#endif\n\tdelayed()\n", ("unindented-spawn", 2))
            self.check(f"/proc/test()\n\t{spawn}\n\n/proc/other()\n", ("unindented-spawn", 2))
            self.check(f"/proc/test()\n\t{spawn}\n", ("unindented-spawn", 2))

    def test_spawn_with_a_body(self):
        for spawn in ("spawn(5)", "spawn", "if(x) spawn(5)"):
            self.check(f"/proc/test()\n\t{spawn}\n\t\tdelayed()\n\tright_away()\n")
            self.check(f"/proc/test()\n\t{spawn}\n\n// A comment\n#ifdef TEST\n\t\tdelayed()\n#endif\n")
        self.check("/proc/test()\n\tspawn(5) delayed()\n\tright_away()\n")
        self.check("#define TEST \\\n\tspawn(5) \\\n\tdelayed()\n")
        self.check("/proc/test()\n\tspawn(5)\n\t{\n\t\tdelayed()\n\t}\n")
        self.check("/proc/spawn_test()\n\tspawn_loot()\n")
        self.check("/obj/effect/spawn\n/proc/test()\n\tvar/type = /obj/effect/spawn\n\treturn type\n")


if __name__ == "__main__":
    unittest.main()
