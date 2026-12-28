### Who is covered on the news?

We merge the [Stanford Cable TV News Analyzer data](https://tvnews.stanford.edu/) with [Voteview](https://voteview.com/), [DIME](https://data.stanford.edu/dime) and [federal service records](https://github.com/unitedstates/congress-legislators) to study the ideology of politicians who appear on cable news.

We have four hypotheses.

1. We hypothesize a sharp skew in the coverage with the president and a few other prominent national politicians hogging most of the coverage.
2. We hypothesize that executives are covered more than the legislative or the judicial branch.
3. We hypothesize that extreme politicians are covered more than moderate politicians.
4. We hypothesize that partisan channels cover extreme members of the other party more often than their own party.

### Screen time

Stanford's August 2020 list includes 1,489 names with at least ten hours of estimated screen time. After excluding presenters, 1,225 names remain. Our [original crosswalk](output/name-to-icpsr.csv) proposes IDs for 388 of them. The [50 most visible names](output/top50.png) account for 60.19% of the 1,685,886 person-minutes in that group. [Excluding Trump and Obama](output/top50-without-trump-obama.png), the next 50 account for 50.23% of the remaining minutes.

We [checked 14 names against dated broadcasts](scripts/review.md). We could link 245 of the 388 original proposals and three additional names to someone who served in the House, Senate, presidency or vice presidency during the study period. Together these 248 names account for 1,173,471 person-minutes. The remaining 143 proposals account for 519,713. The broadcasts identify guests on particular programs. The attribution of each name's full screen time to one person remains an assumption.

![Estimated person-minutes by federal service, including all unclassified proposals](output/service.png)

We have one total per name. For example, Mike Pence served in the House and as vice president during this period. We cannot tell how many of his 22,085 minutes fell in either term. The office totals depend on which names we could link and how many people served in each office. They cannot establish which branch received more coverage.

### Ideology

We compare the distribution of scores when each name counts equally with the distribution when each minute counts equally. For each measure, we use the most recent available score for that ID. We retain only roster matches with that score.

![Shares of names and screen minutes at or below each Voteview or DIME score](output/ideology.png)

Among 246 names with Voteview scores, the mean absolute score is 0.454 per name and 0.462 when weighted by minutes. This comparison describes people who made the list. The file omits anyone below the screen-time threshold and gives no breakdown by channel. It cannot establish whether outlets favor extremists or whether that tendency differs by party and channel.

The [manuscript](ms/polarnews.tex) describes a separate study of transcripts and online news. Screen time does not measure citations, invitations or statements by guests.

### Reproduce the figures

From the repository root with Python 3.13 and uv, run the following commands.

```sh
uv venv --python 3.13
uv pip install -r scripts/requirements.txt
.venv/bin/python scripts/screen_time.py
.venv/bin/python scripts/figures.py
.venv/bin/python -m unittest discover -s tests
```

The [linkage rules and notebook instructions](scripts/readme.md) describe the [analysis file](output/for-plots.csv), all exclusions and how to rebuild the [term records](raw/readme.md).

### Authors

Lucas Shen and Gaurav Sood
