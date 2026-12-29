# Data sources

Raw publisher files live in `data/raw/` and are never edited. Curated crosswalks, service terms, and review records live in `data/reference/`. Generated analysis tables live in `data/build/`.

## Raw files (`data/raw/`)

- **`sctvna.csv`** — Stanford Cable TV News Analyzer list of 1,489 individuals with at least 10 hours of estimated screen time as of August 1, 2020. Source: <https://tvnews.stanford.edu/data/people> (downloaded September 26, 2020).
- **`HSall_members.csv`** — Voteview legislator and presidential NOMINATE records for all Congresses. Source: <https://voteview.com/data> (downloaded September 15, 2020).
- **`dime_recipients_1979_2014.csv`** — DIME recipient CFscores (1979–2014) and codebook (`dime_codebook_v2.pdf`). Source: <https://dataverse.harvard.edu/dataset.xhtml?persistentId=doi:10.7910/DVN/O5PX0B> (downloaded September 15, 2020).
- **`dime_cong_elections_current.csv`** — DIME 1980–2018 congressional elections file and codebook (`codebook_dime_cong_elections.pdf`). Source: <https://web.stanford.edu/~bonica/data.html> (downloaded September 26, 2020).

## Reference files (`data/reference/`)

- **`name_to_icpsr.csv`** — Original manual crosswalk proposing IDs for 388 nonpresenter Stanford names.
- **`identity_review.csv`** and **`identity_evidence.csv`** — Broadcast verification decisions and Internet Archive caption citations for 14 names (see [docs/identity_review.md](../docs/identity_review.md)).
- **`federal_terms.csv`** — Overlapping service terms (2,993 terms for 1,008 people) extracted from the pinned [congress-legislators roster](https://github.com/unitedstates/congress-legislators/tree/822fa5b2f30bf037fa50183970fc2438af710650) for House members and delegates (`rep`), senators (`sen`), presidents (`prez`), and vice presidents (`viceprez`). A term qualifies if it started by August 1, 2020 and ended after January 1, 2010.

To rebuild `data/reference/federal_terms.csv` from pinned, SHA-256-verified YAML files:

```sh
make terms
# or offline with local YAML copies:
Rscript scripts/rebuild_federal_terms.R --source-dir DIRECTORY
```
