"""check_identity.py checks the archived broadcast evidence for the review.

Verify each name, date and program against the pinned Stanford extract.
Check the cited caption text on the Internet Archive or in local pages.
No screen minutes or service assignments are created here.
"""

import argparse
import csv
import gzip
import hashlib
import logging
import time
from pathlib import Path
from urllib.request import urlopen

import pandas as pd
from bs4 import BeautifulSoup

RAW = Path(__file__).resolve().parents[1] / "raw"
DIGEST = "ef7366fe93d243adbb65690a27aa386a97a4ade3526930165562b8ff46b5f9a2"


def sample_programs(records: list[tuple]) -> None:
    """List the programs used to look for possible namesakes."""
    sample = pd.DataFrame(
        records, columns=["name", "date", "program", "seconds", "archive_id"]
    )
    with (RAW / "identity-review.csv").open() as stream:
        names = [
            r["name"]
            for r in csv.DictReader(stream)
            if r["decision"] in {"add", "replace"}
        ]
    for name in names:
        rows = sample.loc[sample.name.eq(name)]
        ranked = rows.sort_values("seconds", ascending=False)
        top = ranked.drop_duplicates("date").drop_duplicates("program").head(4)
        annual = ranked.groupby(ranked.date.str[:4]).head(1)
        episodes = pd.concat([top, annual.drop_duplicates("program")])
        for item in episodes.archive_id.unique():
            logging.info("%s https://archive.org/details/%s", name, item)


def check_metadata(path: Path, evidence: list[dict], sample: bool) -> None:
    with path.open("rb") as stream:
        if hashlib.file_digest(stream, "sha256").hexdigest() != DIGEST:
            raise ValueError("Unexpected Stanford extract")
    expected = {(row["name"], row["archive_id"]) for row in evidence}
    names = {name for name, _ in expected}
    found = set()
    selected = []
    with gzip.open(path, "rt", encoding="utf8", newline="") as stream:
        rows = csv.reader(stream)
        fields = next(rows)
        name = fields.index("people")
        seconds = fields.index("screentime")
        archive = fields.index("archive_id")
        show = fields.index("show")
        date = fields.index("date")
        for row in rows:
            if row[name] not in names:
                continue
            key = row[name], row[archive]
            if sample and "2010-01-01" <= row[date] <= "2020-08-01":
                selected.append(
                    (
                        row[name],
                        row[date],
                        row[show],
                        float(row[seconds]),
                        row[archive],
                    )
                )
            if key not in expected:
                continue
            if not "2010-01-01" <= row[date] <= "2020-08-01":
                raise ValueError(f"Outside study period: {key}")
            if not float(row[seconds]) > 0 or key in found:
                raise ValueError(
                    f"Check duration and duplicate records: {key}"
                )
            found.add(key)
    if expected != found:
        raise ValueError(f"Missing broadcasts: {expected - found}")
    if sample:
        sample_programs(selected)


def check_captions(row: dict, local: Path | None) -> None:
    item = row["archive_id"]
    if local:
        html = (local / f"{item}.html").read_bytes()
    else:
        time.sleep(1)
        with urlopen(
            f"https://archive.org/details/{item}", timeout=30
        ) as page:
            html = page.read()
    soup = BeautifulSoup(html, "html.parser")
    snippets = soup.select("div.snipin.nosel")
    text = " ".join(s.get_text(" ", strip=True) for s in snippets)
    text = " ".join(text.lower().split())
    phrase = row["caption_fragment"]
    if not text:
        raise ValueError(f"Missing captions for {item}")
    if phrase:
        if phrase not in text:
            raise ValueError(f"Recheck the caption fragment for {item}")
    elif row["name"].split()[-1] in text:
        raise ValueError(f"Recheck the surname in {item}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("metadata", type=Path)
    parser.add_argument("--caption-dir", type=Path)
    parser.add_argument(
        "--sample",
        action="store_true",
        help="List additional programs checked for namesakes",
    )
    args = parser.parse_args()
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    with (RAW / "identity-evidence.csv").open() as f:
        evidence = list(csv.DictReader(f))
    check_metadata(args.metadata, evidence, args.sample)
    for row in evidence:
        check_captions(row, args.caption_dir)
    logging.info(
        "Checked metadata and captions for %d programs", len(evidence)
    )
