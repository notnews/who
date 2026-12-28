#### HSall_members.csv
Voteview data for all congress
* Source: https://voteview.com/data
* Download date: 15 Sep 2020

#### dime_recipients_1979_2014.csv
DIME data 
* Source: https://dataverse.harvard.edu/dataset.xhtml?persistentId=doi:10.7910/DVN/O5PX0B
* Download date: 15 Sep 2020

#### dime_codebook_v2.pdf
Codebook for dime_recipients_1979_2014.csv

#### dime_cong_elections_current.csv
1980-2018 congressional candidates (updated)
* Source: https://web.stanford.edu/~bonica/data.html
* Download date: 26 Sep 2020

#### codebook_dime_cong_elections
Codebook for dime_cong_elections_current.csv

#### sctvna.csv
Stanford Cable TV news analyzer (contains list of ~1400 individuals with at least 10 hours estimated screen time as of 1 Aug 2020)
* Source: https://tvnews.stanford.edu/data/people
* Download date: 26 Sep 2020


#### federal-terms.csv

The [congress-legislators roster](https://github.com/unitedstates/congress-legislators/tree/822fa5b2f30bf037fa50183970fc2438af710650) supplies service dates for House members and delegates, senators, presidents and vice presidents. The extract has 2,993 overlapping terms for 1,008 people. It keeps original term dates, including dates outside the window. The window starts on January 1, 2010, when [Stanford's archive begins](https://news.stanford.edu/stories/2020/08/stanford-launches-ai-powered-tv-news-analyzer), and ends on August 1, 2020, the date of the archived list. A term qualifies if it started by the last day and ended after the first day.

The extract includes GovTrack and Bioguide IDs, campaign IDs separated by a vertical bar, the official name when available, the Wikipedia title recorded in the roster and the source office code. The codes `rep`, `sen`, `prez` and `viceprez` identify the House, Senate, presidency and vice presidency. Dates describe service only. No individual broadcasts are dated in the screen-time list.

To rebuild the extract from the repository root, run `.venv/bin/python scripts/federal_terms.py`. The script checks all three source files against their recorded SHA-256 digests. To use local copies of `legislators-current.yaml`, `legislators-historical.yaml` and `executive.yaml`, add `--source-dir DIRECTORY`. The ordinary analysis uses the checked-in CSV offline.
