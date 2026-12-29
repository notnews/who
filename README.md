# Who is covered on the news?

We merge the [Stanford Cable TV News Analyzer data](https://tvnews.stanford.edu/) with [Voteview](https://voteview.com/), [DIME](https://data.stanford.edu/dime), and [federal service records](https://github.com/unitedstates/congress-legislators) to study the visibility and ideology of politicians who appear on cable news.

We have four hypotheses:

1. A sharp skew in coverage, with the president and a few prominent national politicians taking most screen time.
2. Executives are covered more than the legislative or judicial branch.
3. Extreme politicians are covered more than moderate politicians.
4. Partisan channels cover extreme members of the other party more often than their own party.

## Screen time

Stanford's August 2020 list includes 1,489 names with at least ten hours of estimated screen time. After excluding presenters, 1,225 names remain. Our [original crosswalk](data/reference/name_to_icpsr.csv) proposes IDs for 388 of them. The [50 most visible names](figs/top50.png) account for 60.19% of the 1,685,886 person-minutes in that group. [Excluding Trump and Obama](figs/top50_without_trump_obama.png), the next 50 account for 50.23% of the remaining minutes.

We [checked 14 names against dated broadcasts](docs/identity_review.md). We could link 245 of the 388 original proposals and three additional names to someone who served in the House, Senate, presidency, or vice presidency during the study period. Together these 248 names account for 1,173,471 person-minutes. The remaining 143 proposals account for 519,713. The broadcasts identify guests on particular programs; attributing each name's full screen time to one person remains an assumption.

![Estimated person-minutes by federal service, including all unclassified proposals](figs/service.png)

We have one total per name. For example, Mike Pence served in the House and as vice president during this period, and we cannot tell how many of his 22,085 minutes fell in either term. Office totals depend on which names we could link and how many people served in each office; they cannot establish which branch received more coverage.

## Ideology

We compare the distribution of scores when each name counts equally with the distribution when each minute counts equally. For each measure, we use the most recent available score for that ID and retain only roster matches with that score.

![Shares of names and screen minutes at or below each Voteview or DIME score](figs/ideology.png)

Among 246 names with Voteview scores, the mean absolute score is 0.454 per name and 0.462 when weighted by minutes. This comparison describes people who made the list. The file omits anyone below the screen-time threshold and gives no breakdown by channel, so it cannot establish whether outlets favor extremists or whether that tendency differs by party and channel.

The [manuscript](ms/polarnews.tex) describes a separate study of transcripts and online news. Screen time does not measure citations, invitations, or statements by guests.

## Reproduce the analysis

From the repository root with R (>= 4.3) and the packages listed in [DESCRIPTION](DESCRIPTION):

```sh
make analysis   # build data/build/screen_time.csv and figs/*.png
make review     # print sensitivity comparisons for docs/identity_review.md
make check      # run lintr and testthat
```

See [docs/methods.md](docs/methods.md) for linkage rules, exclusions, and column definitions, [docs/identity_review.md](docs/identity_review.md) for the broadcast audit, and [data/README.md](data/README.md) for raw and reference sources.

## Authors

Lucas Shen and Gaurav Sood
