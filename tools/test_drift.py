"""Tests for drift.py: what it measures, and how release notes describe it.

Run with `make test`. No OpenSCAD and no network: metrics and build records are
small JSON files written to a temporary directory.
"""

import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from catalog import Part, Variant  # noqa: E402
from drift import build_report, release_notes  # noqa: E402

SMALL = {"bbox": [30.0, 20.0, 4.0], "volume_mm3": 2000.0, "area_mm2": 1000.0}
LONGER = {"bbox": [34.0, 20.0, 4.0], "volume_mm3": 2200.0, "area_mm2": 1100.0}
LONGER_NOTES = ("bbox x 30->34\n"
                "volume 2000 -> 2200 (+10.00%)\n"
                "area 1000 -> 1100 (+10.00%)")


class DriftTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.baselines = Path(tmp.name) / "baselines"
        self.out = Path(tmp.name) / "out"
        self.baselines.mkdir()
        self.parts = []

    def add_part(self, name, version, built, released=None,
                 released_version="1.0.0"):
        """Add a part. `built` and `released` map variant name -> metrics;
        `released=None` means it has no previous release."""
        single = list(built) == [name]
        variants = [Variant(v, None if single else v) for v in built]
        part = Part(name=name, path=Path("parts") / name, version=version,
                    status="active", description="", camera=[], variants=variants)
        self.parts.append(part)

        (self.out / name).mkdir(parents=True)
        for variant in variants:
            path = self.out / name / f"{part.artifact_stem(variant)}.metrics.json"
            path.write_text(json.dumps(built[variant.name]))

        if released is not None:
            record = {"version": released_version, "image": "image-a",
                      "artifacts": [{"variant": v, **m} for v, m in released.items()]}
            (self.baselines / f"{name}.build-record.json").write_text(
                json.dumps(record))

    def report(self, image="image-a"):
        return build_report(self.parts, self.baselines, self.out, image)

    def notes(self, name, **kwargs):
        return release_notes(self.report(**kwargs), name)


class BuildReportTest(DriftTest):
    def test_change_without_a_bump_is_drift(self):
        self.add_part("tile", "1.0.0", {"tile": LONGER}, {"tile": SMALL})
        report = self.report()
        self.assertEqual([d["part"] for d in report["drift"]], ["tile"])
        self.assertEqual(report["changed_but_version_bumped"], [])

    def test_change_with_a_bump_is_not_drift(self):
        self.add_part("tile", "1.1.0", {"tile": LONGER}, {"tile": SMALL})
        report = self.report()
        self.assertEqual(report["drift"], [])
        self.assertEqual([d["part"] for d in report["changed_but_version_bumped"]],
                         ["tile"])

    def test_difference_within_tolerance_is_unchanged(self):
        noisy = {**SMALL, "volume_mm3": SMALL["volume_mm3"] * (1 + 1e-6)}
        self.add_part("tile", "1.0.0", {"tile": noisy}, {"tile": SMALL})
        self.assertEqual(self.report()["unchanged"], ["tile"])


class ReleaseNotesTest(DriftTest):
    def test_bumped_part_lists_its_changes(self):
        # The case that used to publish an empty section.
        self.add_part("tile", "1.1.0", {"tile": LONGER}, {"tile": SMALL})
        self.assertEqual(self.notes("tile"), LONGER_NOTES)

    def test_bump_without_a_geometry_change(self):
        self.add_part("tile", "1.0.1", {"tile": SMALL}, {"tile": SMALL})
        self.assertEqual(self.notes("tile"), "No geometry change.")

    def test_other_parts_are_left_out(self):
        self.add_part("tile", "1.0.1", {"tile": SMALL}, {"tile": SMALL})
        self.add_part("tile-big", "1.1.0", {"tile-big": LONGER}, {"tile-big": SMALL})
        self.assertEqual(self.notes("tile"), "No geometry change.")

    def test_missing_baseline(self):
        self.add_part("tile", "1.1.0", {"tile": LONGER})
        self.assertEqual(self.notes("tile"), "(no comparable baseline)")

    def test_toolchain_change_is_mentioned(self):
        self.add_part("tile", "1.1.0", {"tile": LONGER}, {"tile": SMALL})
        self.assertEqual(
            self.notes("tile", image="image-b"),
            LONGER_NOTES + "\n(the toolchain image also changed since that release)")

    def test_variants_are_named(self):
        self.add_part("tile", "1.1.0",
                      {"short": SMALL, "long": LONGER, "new": SMALL},
                      {"short": SMALL, "long": SMALL})
        self.assertEqual(self.notes("tile"),
                         "long: bbox x 30->34\n"
                         "long: volume 2000 -> 2200 (+10.00%)\n"
                         "long: area 1000 -> 1100 (+10.00%)\n"
                         "tile/new: no comparable baseline")


if __name__ == "__main__":
    unittest.main()
