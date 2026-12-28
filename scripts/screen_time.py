"""screen_time.py builds output/for-plots.csv, one row per Stanford name.

Retain all screen minutes and every proposed ID. Use dated terms and a
name check for service groups. Only those groups receive ideology scores.
"""

import logging
import re
import unicodedata
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "raw"
OUTPUT = ROOT / "output"
SCORES = {
    "nominate_dim1": "Voteview NOMINATE",
    "recipient.cfscore": "DIME recipient CFscore",
    "contributor.cfscore": "DIME contributor CFscore",
}
OFFICES = {
    "rep": "House",
    "sen": "Senate",
    "prez": "President",
    "viceprez": "Vice President",
}
MULTIPLE = {
    "rep,sen": "House and Senate",
    "rep,viceprez": "House and Vice President",
}


# 1. The population comes from Stanford. Blank IDs mean unassigned.
def screen_time() -> pd.DataFrame:
    tv = pd.read_csv(RAW / "sctvna.csv", encoding="cp1252", thousands=",")
    tv.columns = ["name", "presenter", "minutes"]
    links = pd.read_csv(
        OUTPUT / "name-to-icpsr.csv", thousands=",", dtype={"icpsr": str}
    )
    # One Stanford character was decoded as Latin-1 in the manual file.
    links["name"] = links.name.str.encode("latin1").str.decode("cp1252")
    links["icpsr"] = links.icpsr.str.strip()
    if links.icpsr.dropna().duplicated().any():
        raise ValueError("Multiple screen names share a proposed ID")
    if not tv.name.is_unique or not links.name.is_unique:
        raise ValueError("Expected unique screen names")
    people = tv.merge(
        links,
        on=["name", "minutes"],
        how="outer",
        validate="1:1",
        indicator=True,
    )
    if not people._merge.eq("both").equals(people.presenter.isna()):
        raise ValueError(
            "Check nonpresenter names and minutes against Stanford"
        )
    if people._merge.eq("right_only").any() or people.minutes.isna().any():
        raise ValueError("An assignment has no Stanford record")
    return people.drop(columns="_merge").sort_values(
        ["minutes", "name"], ascending=[False, True], ignore_index=True
    )


def apply_review(people: pd.DataFrame, review: pd.DataFrame) -> pd.DataFrame:
    """Check each decision against the archived name, ID and minutes."""
    result = people.merge(
        review.drop(columns="reason"),
        how="outer",
        on=["name", "minutes", "proposed_id"],
        validate="1:1",
        indicator=True,
        sort=False,
    )
    if result._merge.eq("right_only").any() or not people.name.is_unique:
        raise ValueError("Review does not match the archived proposals")
    selected = result._merge.eq("both")
    decision = result.decision
    change = decision.isin(["add", "replace"])
    if (
        (
            selected
            & ~decision.isin(["add", "replace", "withhold", "unresolved"])
        ).any()
        or (selected & result.presenter.notna()).any()
        or (decision.eq("add") & result.proposed_id.notna()).any()
        or (
            decision.isin(["replace", "withhold"]) & result.proposed_id.isna()
        ).any()
        or not change.equals(result.reviewed_id.notna())
    ):
        raise ValueError("Invalid review decision")
    result.loc[change, "icpsr"] = result.loc[change, "reviewed_id"]
    result.loc[decision.eq("withhold"), "icpsr"] = pd.NA
    if result.icpsr.dropna().duplicated().any():
        raise ValueError("Two names use the same ID after review")
    return result.drop(columns=["_merge", "reviewed_id"]).sort_values(
        ["minutes", "name"], ascending=[False, True], ignore_index=True
    )


# 2. A campaign is evidence of candidacy, never of service.
def dime() -> pd.DataFrame:
    cols = [
        "cycle",
        "ICPSR2",
        "seat",
        "recipient.cfscore",
        "contributor.cfscore",
    ]
    old = pd.read_csv(
        RAW / "dime_recipients_1979_2014.csv",
        usecols=cols,
        dtype={"ICPSR2": str},
    )
    new = pd.read_csv(
        RAW / "dime_cong_elections_current.csv",
        usecols=[c.replace(".", "_") for c in cols],
        dtype={"ICPSR2": str},
    )
    new.columns = new.columns.str.replace("_cfscore", ".cfscore")
    campaigns = pd.concat(
        [old, new.loc[new.cycle.gt(2014)]], ignore_index=True
    )
    campaigns["icpsr"] = campaigns.ICPSR2.str.strip().str.removesuffix(
        "nominee"
    )
    return campaigns


def name_key(name: str) -> str:
    text = unicodedata.normalize("NFKD", name.split("(")[0].casefold())
    tokens = re.sub("[^a-z ]", "", text).split()
    return " ".join(t for t in tokens if len(t) > 1 and t not in {"jr", "sr"})


def roster_names(
    terms: pd.DataFrame, members: pd.DataFrame, by_bio: pd.Series
) -> pd.Series:
    # Voteview sometimes spells out a middle name missing from the roster.
    official = members.dropna(subset="bioguide_id")[["bioguide_id", "bioname"]]
    official = official.drop_duplicates()
    official["govtrack"] = official.bioguide_id.map(by_bio)
    official = official.dropna(subset="govtrack")
    parts = official.bioname.str.split(", ", n=2, expand=True)
    formal = parts[1] + " " + parts[0]
    brief = parts[1].str.split().str[0] + " " + parts[0]
    roster = terms[["govtrack", "full_name", "title"]].drop_duplicates()
    names = roster.merge(
        official.assign(formal=formal, brief=brief)[
            ["govtrack", "formal", "brief"]
        ],
        how="left",
        on="govtrack",
    )
    aliases = names.melt(id_vars="govtrack").dropna()
    aliases["key"] = aliases.value.map(name_key)
    return aliases.groupby("key").govtrack.agg(set)


def fec_links(terms: pd.DataFrame) -> pd.DataFrame:
    """Keep only campaign IDs unique to a single roster member."""
    pairs = terms.dropna(subset="fec")[["govtrack", "fec"]]
    ids = pairs.fec.str.split("|", regex=False)
    pairs = pairs.assign(fec=ids).explode("fec").drop_duplicates()
    return pairs.drop_duplicates("fec", keep=False)


def dime_ids(
    matches: pd.DataFrame,
    terms: pd.DataFrame,
    candidates: pd.Series,
    use_fec: bool,
) -> pd.Series:
    """Use the supplied ID first, then one unambiguous FEC candidate ID."""
    linked = matches.govtrack.notna()
    ids = matches.icpsr.where(linked & matches.icpsr.isin(candidates))
    if use_fec:
        pairs = fec_links(terms)
        available = pairs.loc[pairs.fec.isin(candidates)]
        unique = available.drop_duplicates("govtrack", keep=False)
        ids = ids.fillna(
            matches.govtrack.map(unique.set_index("govtrack").fec)
        )
    if ids.dropna().duplicated().any():
        raise ValueError("Multiple matches use the same DIME candidate ID")
    return ids


def service_links(
    assigned: pd.DataFrame, terms: pd.DataFrame, members: pd.DataFrame
) -> pd.DataFrame:
    """Require a shared ID, a compatible name, and a term in the window."""
    groups = terms.groupby("govtrack")
    offices = groups.office.agg(lambda x: ",".join(sorted(set(x))))
    roles = offices.map(OFFICES | MULTIPLE)
    if roles.isna().any():
        raise ValueError(
            f"Unlabeled service patterns: {offices[roles.isna()]}"
        )
    bio = terms.dropna(subset="bioguide_id")[["bioguide_id", "govtrack"]]
    by_bio = bio.drop_duplicates().set_index("bioguide_id").govtrack
    by_fec = fec_links(terms).set_index("fec").govtrack

    vote = members.loc[members.icpsr.isin(assigned.icpsr)]
    records = vote[["icpsr", "bioname", "bioguide_id"]].drop_duplicates()
    proposed = assigned.merge(records, on="icpsr", how="left", validate="1:1")
    ids = proposed.bioguide_id.map(by_bio).fillna(proposed.icpsr.map(by_fec))
    # The President row for Donald Trump has no Bioguide ID in either file.
    trump = proposed.icpsr.eq("99912") & proposed.bioname.eq(
        "TRUMP, Donald John"
    )
    ids.loc[trump] = 412733

    candidates = roster_names(terms, members, by_bio)
    keys = proposed.name.map(name_key)
    matches = keys.map(candidates)
    multiple = matches.str.len().gt(1)
    linked = pd.Series(
        [
            isinstance(pool, set) and pool == {person}
            for pool, person in zip(matches, ids)
        ]
    )
    proposed["status"] = "No term for proposed ID"
    proposed.loc[ids.notna(), "status"] = "Name mismatch"
    proposed.loc[ids.notna() & multiple, "status"] = "Ambiguous name"
    proposed.loc[linked, "status"] = "Roster match"
    proposed["govtrack"] = ids.where(linked).astype("Int64")
    proposed["service"] = proposed.govtrack.map(roles)
    # A Federal Election Commission ID can match a legislative term even
    # when the crosswalk did not supply the corresponding Voteview ID.
    service_bio = groups.bioguide_id.first()
    proposed["bioguide_id"] = proposed.govtrack.map(service_bio)
    proposed["voteview_id"] = proposed.icpsr.where(
        linked & proposed.bioname.notna()
    )
    missing = linked & proposed.voteview_id.isna()
    available = members.loc[
        members.bioguide_id.isin(proposed.loc[missing, "bioguide_id"]),
        ["bioguide_id", "icpsr"],
    ].drop_duplicates()
    if available.bioguide_id.duplicated().any():
        raise ValueError("Ambiguous Voteview ID for a roster member")
    proposed.loc[missing, "voteview_id"] = proposed.loc[
        missing, "bioguide_id"
    ].map(available.set_index("bioguide_id").icpsr)
    proposed["bioname"] = proposed.voteview_id.map(
        members.drop_duplicates("icpsr").set_index("icpsr").bioname
    )
    if proposed.govtrack.dropna().duplicated().any():
        raise ValueError("Two screen names map to one roster member")
    return proposed


# 3. The most recent available value can differ by score, even for one ID.
def latest(
    records: pd.DataFrame, measure: str, period: str, label: str
) -> pd.DataFrame:
    valid = records.dropna(subset=[measure])
    last = valid[period].eq(valid.groupby("icpsr")[period].transform("max"))
    scores = valid.loc[last, ["icpsr", period, measure]].drop_duplicates()
    if scores.icpsr.duplicated().any():
        raise ValueError(f"Conflicting {measure} in the same {period}")
    return scores.rename(columns={period: label})


def build(*, reviewed: bool = True, use_fec: bool = True) -> pd.DataFrame:
    people = screen_time()
    people["proposed_id"] = people.icpsr
    if reviewed:
        review = pd.read_csv(
            RAW / "identity-review.csv",
            dtype={"proposed_id": str, "reviewed_id": str},
        )
        people = apply_review(people, review)
    else:
        people["decision"] = pd.NA
    members = pd.read_csv(RAW / "HSall_members.csv", dtype={"icpsr": str})
    terms = pd.read_csv(RAW / "federal-terms.csv")
    assigned = people.loc[people.icpsr.notna(), ["icpsr", "name"]]
    matches = service_links(assigned, terms, members)
    campaigns = dime()
    ids = pd.concat([assigned.icpsr, fec_links(terms).fec])
    campaigns = campaigns.loc[campaigns.icpsr.isin(ids)]
    candidacies = campaigns.loc[
        ~campaigns.seat.isin(
            ["federal:committee", "state:committee", "federal:527"]
        )
    ]
    unknown = ~matches.icpsr.isin(members.icpsr) & matches.govtrack.isna()
    matches.loc[unknown, "status"] = "ID not found"
    matches.loc[unknown & matches.icpsr.isin(campaigns.icpsr), "status"] = (
        "Committee"
    )
    matches.loc[unknown & matches.icpsr.isin(candidacies.icpsr), "status"] = (
        "DIME only"
    )

    matches["dime_id"] = dime_ids(matches, terms, candidacies.icpsr, use_fec)
    vote = members.loc[members.icpsr.isin(matches.voteview_id.dropna())]
    dime_rows = candidacies.loc[
        candidacies.icpsr.isin(matches.dime_id.dropna())
    ]
    vv = latest(vote, "nominate_dim1", "congress", "congress")
    matches = matches.merge(
        vv.rename(columns={"icpsr": "voteview_id"}),
        how="left",
        on="voteview_id",
        validate="m:1",
    )
    scores = [
        latest(dime_rows, "recipient.cfscore", "cycle", "recipient_cycle"),
        latest(dime_rows, "contributor.cfscore", "cycle", "contributor_cycle"),
    ]
    for values in scores:
        matches = matches.merge(
            values.rename(columns={"icpsr": "dime_id"}),
            on="dime_id",
            how="left",
            validate="m:1",
        )

    out = people.merge(
        matches, how="left", on=["name", "icpsr"], validate="1:1"
    )
    out.loc[out.icpsr.isna(), "status"] = "No proposed ID"
    out.loc[out.presenter.notna(), "status"] = "Presenter"
    out.loc[out.decision.eq("withhold"), "status"] = "Conflicting evidence"
    if reviewed:
        accepted = out.decision.isin(["add", "replace"])
        rejected = out.decision.isin(["withhold", "unresolved"])
        if (accepted & out.service.isna()).any() or (
            rejected & out.service.notna()
        ).any():
            raise ValueError("Review decisions and roster links disagree")
    # Preserve the original ID even when the reviewed link changed or failed.
    out["icpsr"] = out.pop("proposed_id")
    if not out.minutes.equals(people.minutes) or out.status.isna().any():
        raise ValueError("Lost screen minutes or unfinished links")
    for col in ["congress", "recipient_cycle", "contributor_cycle"]:
        out[col] = out[col].astype("Int64")
    return out


if __name__ == "__main__":
    logging.basicConfig(level=logging.INFO, format="%(message)s")
    result = build()
    logging.info(
        "By link status\n%s",
        result.groupby("status").minutes.agg(["size", "sum"]),
    )
    logging.info(
        "By service\n%s",
        result[result.icpsr.notna() | result.service.notna()]
        .fillna({"service": "Unclassified"})
        .groupby("service")
        .minutes.agg(["size", "sum"]),
    )
    result.to_csv(OUTPUT / "for-plots.csv", index=False)
