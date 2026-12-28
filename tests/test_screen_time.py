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
from screen_time import (  # noqa: E402
    SCORES,
    apply_review,
    build,
    dime_ids,
    latest,
)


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
        self.assertEqual(table.names.sum(), 391)
        self.assertEqual(table.minutes.sum(), 1693184)
        self.assertEqual(table.loc["Unclassified"].to_list(), [143, 519713])
        self.assertEqual(table.loc["House only"].to_list(), [150, 383024])
        self.assertEqual(table.loc["Senate only"].to_list(), [79, 341668])
        self.assertEqual(table.loc["President"].to_list(), [2, 360842])
        self.assertEqual(table.loc["House and Senate"].to_list(), [15, 31720])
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
            ("dennis ross", "Conflicting evidence"),
            ("hillary clinton", "No term for proposed ID"),
            ("michael bloomberg", "Committee"),
            ("scott walker", "DIME only"),
            ("richard wolffe", "DIME only"),
            ("patrick murphy", "Ambiguous name"),
            ("robert gibbs", "Name mismatch"),
            ("mike gallagher", "Conflicting evidence"),
        ]:
            self.assertEqual(self.by_name.at[person, "status"], status)
        excluded = self.people.loc[self.people.status.ne("Roster match")]
        self.assertTrue(excluded[["service", *SCORES]].isna().all().all())

    def test_review_preserves_the_original_crosswalk(self):
        original = build(reviewed=False, use_fec=False)
        for field in ["icpsr", "name", "minutes", "presenter"]:
            pd.testing.assert_series_equal(original[field], self.people[field])
        self.assertEqual(original.service.notna().sum(), 244)
        self.assertEqual(
            original.loc[original.service.notna(), "minutes"].sum(), 1161119
        )
        self.assertEqual(self.assigned.service.notna().sum(), 245)
        linked = self.people.loc[self.people.service.notna()]
        self.assertEqual(len(linked), 248)
        self.assertEqual(linked.minutes.sum(), 1173471)
        self.assertEqual(linked.minutes.nlargest(50).sum(), 840548)
        self.assertEqual(
            self.people.loc[
                original.service.fillna("").ne(self.people.service.fillna("")),
                "name",
            ].to_list(),
            self.people.loc[
                self.people.decision.isin(["replace", "add", "withhold"]),
                "name",
            ].to_list(),
        )
        self.assertEqual(self.by_name.at["chris murphy", "icpsr"], "SC142654")
        self.assertEqual(self.by_name.at["chris murphy", "dime_id"], "20707")
        self.assertEqual(self.by_name.at["evan bayh", "voteview_id"], "49901")
        self.assertEqual(
            self.by_name.at["josh hawley", "dime_id"], "S8MO00160"
        )
        self.assertEqual(
            self.by_name.at["mitt romney", "dime_id"], "S8UT00176"
        )
        self.assertEqual(self.by_name.at["ilhan omar", "dime_id"], "H8MN05239")

    def test_review_has_broadcast_evidence_and_rejects_stale_ids(self):
        evidence = pd.read_csv(ROOT / "raw/identity-evidence.csv")
        review = pd.read_csv(ROOT / "raw/identity-review.csv", dtype=str)
        self.assertEqual(set(evidence.name), set(review.name))
        self.assertEqual(len(review), 14)
        dated = evidence.archive_id.str.split("_").str[1]
        self.assertTrue(dated.between("20100101", "20200801").all())
        for row in review.itertuples():
            if row.decision in ["add", "replace", "withhold"]:
                self.assertGreaterEqual(
                    dated[evidence.name.eq(row.name)].nunique(), 2
                )
        stale = review.head(1).copy()
        stale["minutes"] = stale.minutes.astype(int)
        stale["proposed_id"] = "not the original ID"
        base = self.people[["name", "minutes", "icpsr", "presenter"]].copy()
        base["proposed_id"] = base.icpsr
        with self.assertRaisesRegex(ValueError, "archived proposals"):
            apply_review(base, stale)

    def test_fec_crosswalk_rejects_conflicts(self):
        terms = pd.DataFrame(
            {
                "govtrack": [1, 2, 3, 4, 5, 6],
                "fec": ["A", "B|C", "D", "D", "E", "F"],
            }
        )
        proposals = pd.DataFrame(
            {"govtrack": range(1, 7), "icpsr": ["1", "2", "3", "4", "5", "6"]}
        )
        candidates = pd.Series(["A", "B", "C", "D", "E", "5"])
        out = dime_ids(proposals, terms, candidates, True)
        # A unique alternative, two candidates, a shared ID, a direct match,
        # and no supported candidacy.
        self.assertEqual(out.fillna("").to_list(), ["A", "", "", "", "5", ""])
        proposals.loc[5, "icpsr"] = "A"
        with self.assertRaisesRegex(ValueError, "same DIME"):
            dime_ids(proposals, terms, candidates, True)

    def test_scores_against_source_records(self):
        # A second pass with csv.DictReader avoids the analysis joins.
        targets = self.people.dropna(subset=["govtrack"])
        ids = set(targets.dime_id.dropna()) | set(targets.voteview_id.dropna())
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
                key = row.dime_id if "cfscore" in measure else row.voteview_id
                if (key, measure) in expected:
                    self.assertAlmostEqual(
                        row[measure], expected[key, measure][1]
                    )
                else:
                    self.assertTrue(pd.isna(row[measure]))

    def test_scores_use_their_own_denominators(self):
        actual = score_summary(self.people)
        expected = [
            (246, 939748, 0.454, 0.462),
            (247, 940795, 0.967, 1.080),
            (220, 826300, 0.971, 1.001),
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
