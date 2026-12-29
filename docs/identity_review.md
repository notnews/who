# Which names can we link to an officeholder?

The [2020 screen-time list](../data/raw/sctvna.csv) gives a name and a single estimate of screen time. It has no broadcast IDs. We used [Stanford's later program-level data](https://github.com/notnews/tv_meta_stanford/tree/9fef180affd4a3139d83420516a26ac30d53ccd6) to find broadcasts from January 1, 2010 through August 1, 2020 with positive screen time under the same label. We then checked the Internet Archive captions for those broadcasts. All estimates below use the original 2020 minutes.

The review covers 14 names. Ten nonpresenter names without a service link matched a roster name after normalization. Two more had an ID pointing to an officeholder whose name differed. We also checked two prior matches with possible namesakes, Mike Gallagher and Dennis Ross. We have not manually checked the entire roster.

We looked for introductions or exchanges identifying a guest by name and role on at least two dates before adding or replacing an ID. For all six such links we checked multiple programs and years for evidence of other people sharing the label. The sample favors longer appearances. A missing mention tells us little. For instance, several early programs with a Josh Hawley label do not mention his surname. Even clear introductions cannot establish who appears in every segment or whether the later data use exactly the same labels as in 2020. We leave a name unclassified when the evidence conflicts.

## Decisions

The [review file](../data/reference/identity_review.csv) preserves the original proposals and records each decision. The [caption references](../data/reference/identity_evidence.csv) include short search strings for the programs below. A blank string means the captions contain no occurrence of the surname.

| Name | Minutes | Decision | Evidence | Broadcasts |
|---|---:|---|---|---|
| Chris Murphy | 4,389 | Replace | The broadcasts identify Connecticut's senator. The proposed state campaign is in South Carolina. | [2017-10-08](https://archive.org/details/CNNW_20171008_130000_State_of_the_Union_With_Jake_Tapper) · [2018-02-15](https://archive.org/details/MSNBCW_20180215_080000_All_In_With_Chris_Hayes) |
| Robert Gibbs | 4,079 | Unresolved | The broadcast identifies the White House press secretary. The proposed ID belongs to Representative Bob Gibbs. | [2010-07-26](https://archive.org/details/CNN_20100726_170000_CNN_Newsroom) |
| Donald Trump Jr. | 3,667 | Unresolved | The program distinguishes the son from the father. Dropping the suffix would match his father. | [2016-07-20](https://archive.org/details/CNNW_20160720_010000_Americas_Choice_2016_Republican_National_Convention) |
| Charlie Dent | 3,217 | Add | The broadcasts identify the Pennsylvania representative. | [2018-05-11](https://archive.org/details/MSNBCW_20180511_210000_MTP_Daily) · [2019-11-30](https://archive.org/details/CNNW_20191130_180000_CNN_Newsroom_With_Fredricka_Whitfield) |
| Beto O’Rourke | 3,047 | Add | The broadcasts identify the Texas representative in a Senate campaign and after leaving the House. | [2018-10-18](https://archive.org/details/CNNW_20181018_230000_CNN_Texas_Senate_Town_Hall) · [2019-05-22](https://archive.org/details/CNNW_20190522_020000_Cnn_Town_Hall) |
| Jesse Jackson | 1,520 | Unresolved | The speaker identifies Jesse Jackson Jr. as his son. The son served in the House. | [2018-08-31](https://archive.org/details/MSNBCW_20180831_190000_MSNBC_Live_With_Ali_Velshi) |
| John F. Kennedy | 1,473 | Unresolved | An assassination retrospective concerns the president. A normalized name also matches Louisiana's senator. | [2013-11-17](https://archive.org/details/MSNBCW_20131117_130000_Up_WSteve_Kornacki) |
| Jamie Raskin | 1,407 | Replace | The broadcasts identify Maryland's representative. The proposed ID refers to a state campaign. | [2019-06-02](https://archive.org/details/MSNBCW_20190602_140000_AM_Joy) · [2019-10-16](https://archive.org/details/MSNBCW_20191016_020000_The_Last_Word_With_Lawrence_ODonnell) |
| Patrick Murphy | 1,145 | Unresolved | Programs identify both a Pennsylvania representative and a Florida representative. Their minutes cannot be separated. | [2013-05-11](https://archive.org/details/MSNBCW_20130511_120000_Up_WSteve_Kornacki) · [2016-06-15](https://archive.org/details/CNNW_20160615_210000_Situation_Room_With_Wolf_Blitzer) |
| Josh Hawley | 1,034 | Add | The broadcasts identify Missouri's senator. Some earlier broadcasts do not identify a guest by that name. | [2020-04-24](https://archive.org/details/FOXNEWSW_20200424_100000_FOX_and_Friends) · [2020-05-20](https://archive.org/details/FOXNEWSW_20200520_230000_The_Story_With_Martha_MacCallum) |
| Mike Gallagher | 1,020 | Withhold | Both the radio host and the Wisconsin representative appear in programs with this label. | [2010-09-21](https://archive.org/details/FOXNEWS_20100921_070000_Red_Eye) · [2020-01-08](https://archive.org/details/MSNBCW_20200108_110000_Morning_Joe) |
| Evan Bayh | 969 | Replace | The broadcasts identify Indiana Senator Evan Bayh. The proposed ID belongs to Birch Bayh. | [2010-02-16](https://archive.org/details/MSNBC_20100216_110000_Morning_Joe) · [2018-11-01](https://archive.org/details/CNNW_20181101_150000_At_This_Hour_With_Kate_Bolduan) |
| Dennis Ross | 691 | Withhold | The broadcasts identify the diplomat. The proposed ID belongs to a Florida representative. | [2012-09-27](https://archive.org/details/MSNBCW_20120927_170000_Andrea_Mitchell_Reports) · [2015-10-12](https://archive.org/details/MSNBCW_20151012_100000_Morning_Joe) |
| Johnny Rutherford | 673 | Unresolved | Neither program identifies Representative John Rutherford by surname in the captions. | [2019-05-02](https://archive.org/details/FOXNEWSW_20190502_230000_The_Story_With_Martha_MacCallum) · [2020-06-29](https://archive.org/details/FOXNEWSW_20200629_060000_FOX_News_Sunday_With_Chris_Wallace) |

## How the comparison changes

Three replacements add 6,765 person-minutes to the matched sample. Three names without proposed IDs add 7,298. Withholding two conflicting matches removes 1,711. The original 388 proposals still account for 1,685,886 person-minutes, 60.19% of which go to the top 50. With three additions the corresponding share is 59.93%. Among roster matches alone it moves from 72.34% to 71.63%.

| Service during the period | Names before | Minutes before | Names after | Minutes after |
|---|---:|---:|---:|---:|
| House only | 149 | 377,064 | 150 | 383,024 |
| President | 2 | 360,842 | 2 | 360,842 |
| Senate only | 77 | 339,665 | 79 | 341,668 |
| Vice President | 1 | 34,132 | 1 | 34,132 |
| House and Senate | 14 | 27,331 | 15 | 31,720 |
| House and Vice President | 1 | 22,085 | 1 | 22,085 |
| All roster matches | 244 | 1,161,119 | 248 | 1,173,471 |
| Unclassified | 144 | 524,767 | 143 | 519,713 |

We separately checked whether DIME records the candidate under a Federal Election Commission ID. The [unique ID rule](methods.md#scores-and-figures) adds recipient scores for Josh Hawley, Ilhan Omar and Mitt Romney. It changes neither service groups nor the contributor scores. The last two columns give the mean absolute score.

| Measure | Sample | Names | Minutes | Per name | Per minute |
|---|---|---:|---:|---:|---:|
| Voteview NOMINATE | Original | 242 | 927,396 | 0.457 | 0.464 |
| Voteview NOMINATE | After review | 246 | 939,748 | 0.454 | 0.462 |
| DIME recipient | Original | 241 | 898,153 | 0.961 | 1.081 |
| DIME recipient | After review | 244 | 909,471 | 0.963 | 1.082 |
| DIME recipient | After review and FEC lookup | 247 | 940,795 | 0.967 | 1.080 |
| DIME contributor | Original | 217 | 814,931 | 0.968 | 0.999 |
| DIME contributor | After review | 220 | 826,300 | 0.971 | 1.001 |

## Reproduce the review

From the repository root, run `make review` (`Rscript scripts/05_compare_review.R`) to reproduce the comparisons offline. The [original proposal file](../data/reference/name_to_icpsr.csv) is unchanged.

To check the 24 program references separately, use the [archived 83 MB metadata file](https://raw.githubusercontent.com/notnews/tv_meta_stanford/9fef180affd4a3139d83420516a26ac30d53ccd6/data/people_screentime.csv.gz) and run `Rscript scripts/check_identity.R /path/to/people_screentime.csv.gz`. The script verifies the file digest, each name and broadcast pairing, positive duration, dates, and the cited text in public caption pages. Add `--caption-dir DIRECTORY` to read saved Internet Archive pages named `<archive_id>.html` instead. No videos are needed.

The optional `--sample` flag lists programs checked for competing namesakes among the six proposed additions and replacements. For each name, sort programs by screen time, keep the first per date and then the first per show, and inspect the first four. Also inspect the highest-duration program each year, keeping the largest when a show repeats. The presence of a caption fragment is a reproducibility check. Interpreting the introduction and applying the name to the original aggregate remain judgment calls.
