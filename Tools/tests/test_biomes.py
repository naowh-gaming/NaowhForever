"""Tests for Tools/build/biomes.py: the client's tables read into which biomes each area counts as. Offline,
made-up tables. From the repo root:

    python -m unittest discover -s Tools/tests
"""
import csv
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "build"))
import biomes  # noqa: E402

TABLES = {
    "Spell": [{"ID": 1, "Description_lang": "Restores $s1 Health per 5 sec in Swamp areas."},
              {"ID": 2, "Description_lang": "Increases Spirit by $s1 in Haunted areas."},
              {"ID": 3, "Description_lang": "Movement speed increased by $s1% in Elwynn Forest."}],
    "SpellCastingRequirements": [{"SpellID": 1, "RequiredAreasID": 10}, {"SpellID": 2, "RequiredAreasID": 20},
                                 {"SpellID": 3, "RequiredAreasID": 30}],
    # Group 10 (Swamp) is the zone 100; group 20 (Haunted) is its subzone 101, which holds 102.
    "AreaGroupMember": [{"AreaGroupID": 10, "AreaID": 100}, {"AreaGroupID": 20, "AreaID": 101},
                        {"AreaGroupID": 30, "AreaID": 200}],
    "AreaTable": [{"ID": 100, "ParentAreaID": 0}, {"ID": 101, "ParentAreaID": 100},
                  {"ID": 102, "ParentAreaID": 101}, {"ID": 103, "ParentAreaID": 100},
                  {"ID": 200, "ParentAreaID": 0}],
}


class Build(unittest.TestCase):
    def setUp(self):
        self.folder = tempfile.mkdtemp()
        for name, rows in TABLES.items():
            with open(os.path.join(self.folder, name + ".csv"), "w", newline="", encoding="utf-8") as f:
                writer = csv.DictWriter(f, fieldnames=list(rows[0]))
                writer.writeheader()
                writer.writerows(rows)

    def test_biomes_are_named_from_their_spells(self):
        order, _, unnamed = biomes.Build(self.folder)
        self.assertEqual(order, ["Haunted", "Swamp"])
        self.assertEqual(list(unnamed), [30])

    def test_a_group_no_spell_describes_takes_its_name_from_names(self):
        with mock.patch.dict(biomes.NAMES, {30: "Strongholds"}):
            order, entries, unnamed = biomes.Build(self.folder)
        self.assertEqual(order, ["Haunted", "Strongholds", "Swamp"])
        self.assertEqual(entries[200], (0, [2]))
        self.assertEqual(unnamed, {})

    def test_a_subzone_inside_a_subzone_keeps_the_biome_above_it(self):
        _, entries, _ = biomes.Build(self.folder)
        self.assertEqual(entries[100], (0, [2]))
        self.assertEqual(entries[101], (100, [1]))
        self.assertEqual(entries[102], (100, [1]))
        self.assertNotIn(103, entries)


if __name__ == "__main__":
    unittest.main()
