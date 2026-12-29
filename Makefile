.PHONY: analysis screen_time rankings service ideology review terms format lint test check

analysis: screen_time rankings service ideology

screen_time:
	Rscript scripts/01_prepare_screen_time.R

rankings: screen_time
	Rscript scripts/02_plot_rankings.R

service: screen_time
	Rscript scripts/03_plot_service.R

ideology: screen_time
	Rscript scripts/04_plot_ideology.R

review:
	Rscript scripts/05_compare_review.R

terms:
	Rscript scripts/rebuild_federal_terms.R

format:
	Rscript -e 'for (dir in c("R", "scripts", "tests")) styler::style_dir(dir)'

lint:
	Rscript -e 'lints <- lapply(c("R", "scripts", "tests"), lintr::lint_dir); print(lints); quit(status = sum(lengths(lints)) > 0)'

test: analysis
	Rscript -e 'testthat::test_dir("tests/testthat", stop_on_failure = TRUE)'

check: lint test
