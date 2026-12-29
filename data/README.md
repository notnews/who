# Data sources

Raw publisher files live in `data/raw/` and are never edited. Curated crosswalks, service terms, and review records live in `data/reference/`. Generated analysis tables live in `data/build/`.

## Raw files (`data/raw/`)

| File | Description | Source and download date |
|---|---|---|
| `sctvna.csv` | Stanford Cable TV News Analyzer list of 1,489 individuals with at least 10 hours of estimated screen time as of August 1, 2020 | [Stanford TV News](https://tvnews.stanford.edu/data/people), September 26, 2020 |
| `HSall_members.csv` | Voteview legislator and presidential NOMINATE records for all Congresses | [Voteview](https://voteview.com/data), September 15, 2020 |
| `dime_recipients_1979_2014.csv` | DIME recipient CFscores (1979–2014); codebook in `dime_codebook_v2.pdf` | [Harvard Dataverse](https://dataverse.harvard.edu/dataset.xhtml?persistentId=doi:10.7910/DVN/O5PX0B), September 15, 2020 |
| `dime_cong_elections_current.csv` | DIME 1980–2018 congressional elections file; codebook in `codebook_dime_cong_elections.pdf` | [Bonica DIME](https://web.stanford.edu/~bonica/data.html), September 26, 2020 |

## Reference files (`data/reference/`)

| File | Description |
|---|---|
| `name_to_icpsr.csv` | Original manual crosswalk proposing IDs for 388 nonpresenter Stanford names |
| `identity_review.csv` | Broadcast verification decisions for 14 names ([docs/identity_review.md](../docs/identity_review.md)) |
| `identity_evidence.csv` | Dated Internet Archive broadcast citations backing each review decision |
| `federal_terms.csv` | 2,993 overlapping service terms for 1,008 people from [congress-legislators](https://github.com/unitedstates/congress-legislators/tree/822fa5b2f30bf037fa50183970fc2438af710650) (`rep`, `sen`, `prez`, `viceprez`, overlapping January 1, 2010 through August 1, 2020) |

To rebuild `data/reference/federal_terms.csv` from pinned, SHA-256-verified YAML files:

```sh
make terms
# or offline with local YAML copies:
Rscript scripts/rebuild_federal_terms.R --source-dir DIRECTORY
```
