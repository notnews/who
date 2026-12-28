### Screen time and public office

[screen_time.py](screen_time.py) builds [for-plots.csv](../output/for-plots.csv) from all 1,489 Stanford names. One person-minute is one person on screen for one minute. When two people appear together, each can contribute a minute.

| Status | Names | Person-minutes |
|---|---:|---:|
| Presenter | 264 | 3,665,726 |
| No proposed ID | 834 | 1,646,071 |
| ID not found | 3 | 18,669 |
| Committee | 2 | 14,446 |
| DIME only | 98 | 313,940 |
| No term for proposed ID | 35 | 165,050 |
| Name mismatch | 2 | 4,752 |
| Ambiguous name | 1 | 1,145 |
| Conflicting evidence | 2 | 1,711 |
| Roster match | 248 | 1,173,471 |
| Total | 1,489 | 7,004,981 |

### How we check the proposed IDs

1. Match the [manual crosswalk](../output/name-to-icpsr.csv) to Stanford on both name and minutes, after reversing a character encoding difference. Require exactly one crosswalk row per nonpresenter. Trim spaces from proposed IDs. The historical column name `icpsr` includes campaign IDs as well as legislator IDs. The [broadcast review](review.md) records additions, replacements and exclusions separately. The output retains each original ID in `icpsr` and records the review decision in `decision`. A blank decision means the initial rule still applies.
2. Link a proposed Voteview ID through the congressional Bioguide ID, or link a Federal Election Commission ID directly to the [term records](../raw/federal-terms.csv). Donald Trump has no Bioguide ID in these sources. We match Voteview's presidential record 99912 for Donald John Trump to GovTrack 412733 in the executive roster. Each term must overlap January 1, 2010 through August 1, 2020. The House group includes delegates. Only the four offices listed in the [README](../README.md) count here.
3. Require the TV name to match a unique person in that roster. Compare the roster's full name and Wikipedia title and Voteview's full and first-plus-last names. Ignore capitalization, punctuation, accents, single initials, parenthetical text and Jr./Sr. A unique match in this roster can still be a namesake outside it. We cannot independently verify who appeared in the footage.
4. Keep unmatched minutes in the file. “No term for proposed ID” applies to the proposed record, even if someone else with that name held office. For example, the ID for David Brooks points to someone who died in 1838. The ID for Evan Bayh points to Birch Evans Bayh. Two Patrick Murphys served in Congress during the window. We do not substitute IDs by name alone.
5. Keep all offices held during the period together for one person. DIME's [codebook](../raw/dime_codebook_v2.pdf), p. 8, defines `seat` as the office sought. A candidacy cannot establish service. A committee has no personal score here. A DIME-only link supplies too little evidence to assign an office or score.

The original 388 proposals define the top 50 plots. The office chart also includes the three additions from the review. A ranking in this subset may differ from one for all federal officeholders.

### Scores and figures

Use Voteview's first NOMINATE dimension and DIME's recipient and contributor CFscores. We take DIME's recipient file through 2014 and congressional elections after 2014 through 2018. Remove the `nominee` suffix from DIME IDs and exclude committees. Within each ID, take the latest nonmissing value of each score separately. Conflicting values in that period stop the build. The output records the ID and Congress or cycle used for each score. Where the ID used for linkage has no DIME candidacy, check the Federal Election Commission IDs from the service roster. Use an alternative only if the ID points to just one roster member and exactly one such ID for that member occurs among DIME candidates. The output distinguishes `dime_id` and `voteview_id`. A score may precede a term or an appearance.

[figures.py](figures.py) prints sample counts, person-minutes and mean absolute scores. The top 50 plots rank all names with proposed IDs, including unresolved proposals. For each ideology panel, divide the number of names at or below a score by the number with a score in that panel. The second curve makes the same calculation with minutes. The House-only and Senate-only panels exclude people who served in more than one listed office. Cross-panel differences can reflect changes in who has a score.

The notebooks call the same scripts. In a Jupyter kernel with the [analysis dependencies](requirements.txt), start with [the merge](01_merge.ipynb), then open [the rankings and federal service](02_fig1_top50.ipynb), [Voteview](04_fig3_density_plot_voteview.ipynb) or [DIME](05_fig3_density_plot_dime.ipynb). The transcript search scripts and their inputs are separate.
