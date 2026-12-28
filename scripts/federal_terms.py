"""federal_terms.py builds raw/federal-terms.csv from congress-legislators.

Keep every term overlapping the period of the Stanford screen-time list.
This small extract lets the analysis run offline.
"""

import argparse
import hashlib
import logging
from pathlib import Path
from urllib.request import urlopen

import pandas as pd
import yaml

ROOT = Path(__file__).resolve().parents[1]
VERSION = "822fa5b2f30bf037fa50183970fc2438af710650"
BASE = "https://raw.githubusercontent.com/unitedstates/congress-legislators/"
SOURCES = {
    "legislators-current": (
        "778204960a84cbf08dd394293f20286d89b2e1a46a36dafebb20be1b4317f93b"
    ),
    "legislators-historical": (
        "c53981d867457bd4bdd2c9c46c7cf92d4165d12353212e15b9147b55134223bf"
    ),
    "executive": (
        "a2ab6d1043f9fb77cffc6ffe97f87d774c7dbdd82bd22919b33e7dba7cba12df"
    ),
}


def roster(source: str, folder: Path | None) -> list:
    """Read pinned, checksummed public data from disk or GitHub."""
    filename = f"{source}.yaml"
    if folder:
        data = (folder / filename).read_bytes()
    else:
        with urlopen(f"{BASE}{VERSION}/{filename}", timeout=60) as stream:
            data = stream.read()
    if hashlib.sha256(data).hexdigest() != SOURCES[source]:
        raise ValueError(f"Unexpected contents of {filename}")
    return yaml.load(
        data, Loader=getattr(yaml, "CSafeLoader", yaml.SafeLoader)
    )


def build(folder: Path | None = None) -> pd.DataFrame:
    rows = []
    for source in SOURCES:
        for person in roster(source, folder):
            ids = person["id"]
            name = person["name"]
            full = name.get("official_full", f"{name['first']} {name['last']}")
            for term in person["terms"]:
                if term["start"] > "2020-08-01" or term["end"] <= "2010-01-01":
                    continue
                rows.append(
                    {
                        "govtrack": ids["govtrack"],
                        "bioguide_id": ids.get("bioguide"),
                        "fec": "|".join(ids.get("fec", [])),
                        "full_name": full,
                        "title": ids.get("wikipedia"),
                        "office": term["type"],
                        "start": term["start"],
                        "end": term["end"],
                    }
                )
    return pd.DataFrame(rows).sort_values(["govtrack", "start", "office"])


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO)
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-dir", type=Path, help="Local YAML directory")
    terms = build(parser.parse_args().source_dir)
    logging.info("%d terms, %d people", len(terms), terms.govtrack.nunique())
    terms.to_csv(ROOT / "raw/federal-terms.csv", index=False)
