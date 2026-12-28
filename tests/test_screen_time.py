"""test_screen_time.py verifies the public CSV, sample and chart totals."""

import csv
import sys
import unittest
from collections import Counter
from pathlib import Path
from unittest.mock import patch

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

from figures import ideology, score_summary, service_table  # noqa: E402
from screen_time import SCORES, build, latest  # noqa: E402


class ScreenTimeTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.people = build()
        cls.by_name = cls.people.set_index("name")
        cls.assigned = cls.people.dropna(subset=["icpsr"])

    def test_saved_file_is_current(self):
        saved = ROOT / "output/for-plots.csv"
        self.assertEqual(saved.read_text(), self.people.to_csv(index=False))

    def test_every_source_record_has_the_original_minutes(self):
        with (ROOT / "raw/sctvna.csv").open(encoding="cp1252") as stream:
            reader = csv.reader(stream)
            next(reader)
            original = Counter(
                (name, int(t.replace(",", ""))) for name, _, t in reader
            )
        actual = Counter(zip(self.people.name, self.people.minutes))
        self.assertEqual(original, actual)
        self.assertEqual(len(self.people), 1489)
        self.assertEqual(self.people.minutes.sum(), 7004981)
        self.assertEqual(len(self.assigned), 388)
        self.assertEqual(self.assigned.minutes.sum(), 1685886)
        self.assertEqual(self.assigned.minutes.nlargest(50).sum(), 1014715)

    def test_six_previously_lost_proposals(self):
        earlier = self.by_name.loc[
            [
                "ben carson",
                "michael d cohen",
                "george zimmerman",
                "steve schmidt",
                "rick wilson",
                "bill richardson",
            ]
        ]
        self.assertEqual(earlier.minutes.sum(), 35384)
        self.assertTrue(earlier.icpsr.notna().all())
        self.assertTrue(earlier.service.isna().all())

    def test_service_groups_count_people_once(self):
        table = service_table(self.people)
        self.assertEqual(table.names.sum(), len(self.assigned))
        self.assertEqual(table.minutes.sum(), self.assigned.minutes.sum())
        self.assertEqual(table.loc["Unclassified"].to_list(), [144, 524767])
        self.assertEqual(table.loc["House only"].to_list(), [149, 377064])
        self.assertEqual(table.loc["Senate only"].to_list(), [77, 339665])
        self.assertEqual(table.loc["President"].to_list(), [2, 360842])
        self.assertEqual(table.loc["House and Senate"].to_list(), [14, 27331])
        self.assertEqual(
            self.by_name.at["joe biden", "service"], "Vice President"
        )
        self.assertEqual(
            self.by_name.at["mike pence", "service"],
            "House and Vice President",
        )
        # A candidate for President can be a House member.
        self.assertEqual(self.by_name.at["ron paul", "service"], "House")
        self.assertEqual(self.by_name.at["rick scott", "voteview_id"], "41903")
        self.assertEqual(self.by_name.at["rick scott", "icpsr"], "S8FL00273")

    def test_groups_agree_with_overlapping_terms(self):
        service = {}
        with (ROOT / "raw/federal-terms.csv").open() as stream:
            for t in csv.DictReader(stream):
                self.assertGreater(t["end"], "2010-01-01")
                self.assertLessEqual(t["start"], "2020-08-01")
                key = int(t["govtrack"])
                service.setdefault(key, set()).add(t["office"])
        self.assertEqual(len(service), 1008)
        labels = {
            "rep": "House",
            "sen": "Senate",
            "prez": "President",
            "viceprez": "Vice President",
        }
        match = self.people.dropna(subset=["service"])
        self.assertTrue(match.govtrack.is_unique)
        for row in match.itertuples():
            expected = {labels[k] for k in service[row.govtrack]}
            self.assertEqual(expected, set(row.service.split(" and ")))

    def test_no_unsupported_scores_or_roles(self):
        for person, status in [
            ("david brooks", "No term for proposed ID"),
            ("evan bayh", "No term for proposed ID"),
            ("hillary clinton", "No term for proposed ID"),
            ("michael bloomberg", "Committee"),
            ("scott walker", "DIME only"),
            ("richard wolffe", "DIME only"),
            ("patrick murphy", "Ambiguous name"),
            ("robert gibbs", "Name mismatch"),
            ("josh hawley", "No proposed ID"),
        ]:
            self.assertEqual(self.by_name.at[person, "status"], status)
        excluded = self.people.loc[self.people.status.ne("Roster match")]
        self.assertTrue(excluded[["service", *SCORES]].isna().all().all())

    def test_scores_against_source_records(self):
        # A second pass with csv.DictReader avoids the analysis joins.
        targets = self.people.dropna(subset=["govtrack"])
        ids = set(targets.icpsr) | set(targets.voteview_id.dropna())
        expected = {}
        for file in [
            "HSall_members.csv",
            "dime_recipients_1979_2014.csv",
            "dime_cong_elections_current.csv",
        ]:
            with (ROOT / "raw" / file).open() as stream:
                for row in csv.DictReader(stream):
                    if file == "HSall_members.csv":
                        key = row["icpsr"]
                        period = int(row["congress"])
                        scores = {"nominate_dim1": row["nominate_dim1"]}
                    else:
                        key = row["ICPSR2"].strip().removesuffix("nominee")
                        if key not in ids:
                            continue
                        if "committee" in row["seat"] or "527" in row["seat"]:
                            continue
                        period = int(row["cycle"])
                        sep = "."
                        if file.endswith("current.csv"):
                            if period <= 2014:
                                continue
                            sep = "_"
                        scores = {
                            k: row[k.replace(".", sep)]
                            for k in [
                                "recipient.cfscore",
                                "contributor.cfscore",
                            ]
                        }
                    if key not in ids:
                        continue
                    for measure, value in scores.items():
                        if value in {"", "NA"}:
                            continue
                        old = expected.get((key, measure), (-1, None))
                        if period > old[0]:
                            expected[key, measure] = (period, float(value))
        for _, row in targets.iterrows():
            for measure in SCORES:
                key = row.icpsr if "cfscore" in measure else row.voteview_id
                if (key, measure) in expected:
                    self.assertAlmostEqual(
                        row[measure], expected[key, measure][1]
                    )
                else:
                    self.assertTrue(pd.isna(row[measure]))

    def test_scores_use_their_own_denominators(self):
        actual = score_summary(self.people)
        expected = [
            (242, 927396, 0.457, 0.464),
            (241, 898153, 0.961, 1.081),
            (217, 814931, 0.968, 0.999),
        ]
        self.assertEqual(
            list(actual.round(3).itertuples(index=False, name=None)), expected
        )
        self.assertTrue(
            self.by_name.loc["donald trump", list(SCORES)].isna().all()
        )

    def test_curves_use_the_stated_names_and_minutes(self):
        with patch("matplotlib.figure.Figure.savefig", autospec=True) as save:
            ideology(self.people)
            axes = save.call_args.args[0].axes
        self.assertEqual(len(axes), 9)
        for i, ax in enumerate(axes):
            score = list(SCORES)[i // 3]
            service = [None, "House", "Senate"][i % 3]
            sample = self.people.dropna(subset=[score])
            if service:
                sample = sample.loc[sample.service.eq(service)]
            # Tall step at a repeated value must include everyone tied there.
            for cutoff in [-0.25, 0, 0.25, float(sample[score].median())]:
                below = sample.loc[sample[score].le(cutoff)]
                shares = [
                    len(below) / len(sample),
                    below.minutes.sum() / sample.minutes.sum(),
                ]
                self.assertEqual(len(ax.lines), len(shares))
                for curve, target in zip(ax.lines, shares):
                    x, y = curve.get_data()
                    self.assertAlmostEqual(y[x <= cutoff][-1], target)

    def test_latest_available_does_not_pool_namesakes(self):
        values = pd.DataFrame(
            {
                "icpsr": ["a", "a", "b"],
                "name": ["Pat", "Pat", "Pat"],
                "cycle": [2010, 2014, 2014],
                "score": [0.1, None, -0.2],
            }
        )
        result = latest(values, "score", "cycle", "year").set_index("icpsr")
        self.assertEqual(result.at["a", "score"], 0.1)
        self.assertEqual(result.at["a", "year"], 2010)
        values.loc[1] = ["a", "Pat", 2010, 0.3]
        with self.assertRaisesRegex(ValueError, "Conflicting"):
            latest(values, "score", "cycle", "year")
