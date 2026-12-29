# Verify the built screen-time dataset, linkage rules, review integrity,
# score calculations against an independent raw-file oracle, and ECDF curves.

source(here::here("R", "config.R"))
source(here::here("R", "screen_time.R"))

people <- build_screen_time(reviewed = TRUE, use_fec = TRUE)
assigned <- dplyr::filter(people, !is.na(.data[["icpsr"]]))

row_for <- function(df, person_name) {
  dplyr::filter(df, .data[["name"]] == person_name)
}

test_that("saved CSV matches current build_screen_time() output", {
  skip_if_not(file.exists(screen_time_csv))
  saved <- readr::read_csv(
    screen_time_csv,
    col_types = readr::cols(
      name = readr::col_character(),
      presenter = readr::col_character(),
      minutes = readr::col_integer(),
      icpsr = readr::col_character(),
      decision = readr::col_character(),
      bioname = readr::col_character(),
      bioguide_id = readr::col_character(),
      status = readr::col_character(),
      govtrack = readr::col_integer(),
      service = readr::col_character(),
      voteview_id = readr::col_character(),
      dime_id = readr::col_character(),
      congress = readr::col_integer(),
      nominate_dim1 = readr::col_double(),
      recipient_cycle = readr::col_integer(),
      recipient_cfscore = readr::col_double(),
      contributor_cycle = readr::col_integer(),
      contributor_cfscore = readr::col_double()
    ),
    show_col_types = FALSE
  )
  expect_equal(saved, people, tolerance = 1e-12)
})

test_that("every source record retains exact Stanford screen minutes", {
  raw_tv <- readr::read_csv(
    sctvna_file,
    col_names = c("name", "presenter", "minutes"),
    skip = 1L,
    col_types = readr::cols(
      name = readr::col_character(),
      presenter = readr::col_character(),
      minutes = readr::col_number()
    ),
    locale = readr::locale(encoding = "Windows-1252"),
    show_col_types = FALSE
  ) |>
    dplyr::mutate(minutes = as.integer(.data[["minutes"]])) |>
    dplyr::arrange(dplyr::desc(.data[["minutes"]]), .data[["name"]])

  expect_equal(people[["name"]], raw_tv[["name"]])
  expect_equal(people[["minutes"]], raw_tv[["minutes"]])
  expect_equal(nrow(people), 1489L)
  expect_equal(sum(people[["minutes"]]), 7004981L)
  expect_equal(nrow(assigned), 388L)
  expect_equal(sum(assigned[["minutes"]]), 1685886L)
  expect_equal(sum(utils::head(sort(assigned[["minutes"]], decreasing = TRUE), 50L)), 1014715L)
})

test_that("six previously lost proposals remain tracked without service", {
  targets <- c(
    "ben carson",
    "michael d cohen",
    "george zimmerman",
    "steve schmidt",
    "rick wilson",
    "bill richardson"
  )
  sub <- dplyr::filter(people, .data[["name"]] %in% targets)
  expect_equal(sum(sub[["minutes"]]), 35384L)
  expect_true(all(!is.na(sub[["icpsr"]])))
  expect_true(all(is.na(sub[["service"]])))
})

test_that("service groups count each person once with expected totals", {
  tbl <- summarize_service(people)
  expect_equal(sum(tbl[["names"]]), 391L)
  expect_equal(sum(tbl[["minutes"]]), 1693184L)

  check_group <- function(grp, exp_names, exp_minutes) {
    row <- dplyr::filter(tbl, .data[["service_group"]] == grp)
    expect_equal(c(row[["names"]], row[["minutes"]]), c(exp_names, exp_minutes))
  }

  check_group("Unclassified", 143L, 519713L)
  check_group("House only", 150L, 383024L)
  check_group("Senate only", 79L, 341668L)
  check_group("President", 2L, 360842L)
  check_group("House and Senate", 15L, 31720L)

  expect_equal(row_for(people, "joe biden")[["service"]], "Vice President")
  expect_equal(row_for(people, "mike pence")[["service"]], "House and Vice President")
  expect_equal(row_for(people, "ron paul")[["service"]], "House")
  expect_equal(row_for(people, "rick scott")[["voteview_id"]], "41903")
  expect_equal(row_for(people, "rick scott")[["icpsr"]], "S8FL00273")
})

test_that("service groups agree with overlapping terms in federal_terms.csv", {
  terms <- readr::read_csv(terms_file, show_col_types = FALSE)
  expect_true(all(terms[["end"]] > study_start))
  expect_true(all(terms[["start"]] <= study_end))
  expect_equal(dplyr::n_distinct(terms[["govtrack"]]), 1008L)

  base_labels <- c(
    rep = "House",
    sen = "Senate",
    prez = "President",
    viceprez = "Vice President"
  )
  expected_by_govtrack <- terms |>
    dplyr::summarise(
      expected = list(sort(unique(unname(base_labels[.data[["office"]]])))),
      .by = "govtrack"
    )

  matched <- dplyr::filter(people, !is.na(.data[["service"]]))
  expect_equal(anyDuplicated(matched[["govtrack"]]), 0L)

  joined <- dplyr::left_join(matched, expected_by_govtrack, by = "govtrack")
  actual_sets <- stringr::str_split(joined[["service"]], " and ") |>
    purrr::map(sort)
  expect_equal(actual_sets, joined[["expected"]])
})

test_that("unsupported statuses receive no service or ideology scores", {
  expected_statuses <- c(
    "david brooks" = "No term for proposed ID",
    "dennis ross" = "Conflicting evidence",
    "hillary clinton" = "No term for proposed ID",
    "michael bloomberg" = "Committee",
    "scott walker" = "DIME only",
    "richard wolffe" = "DIME only",
    "patrick murphy" = "Ambiguous name",
    "robert gibbs" = "Name mismatch",
    "mike gallagher" = "Conflicting evidence"
  )

  purrr::iwalk(
    expected_statuses,
    \(status_val, person_name) {
      expect_equal(row_for(people, person_name)[["status"]], status_val)
    }
  )

  excluded <- dplyr::filter(people, .data[["status"]] != "Roster match")
  score_cols <- c("service", names(score_labels))
  expect_true(all(vapply(excluded[score_cols], \(x) all(is.na(x)), logical(1))))
})

test_that("broadcast review preserves original crosswalk and adds verified links", {
  original <- build_screen_time(reviewed = FALSE, use_fec = FALSE)

  for (col in c("icpsr", "name", "minutes", "presenter")) {
    expect_equal(original[[col]], people[[col]])
  }

  expect_equal(sum(!is.na(original[["service"]])), 244L)
  expect_equal(sum(original[["minutes"]][!is.na(original[["service"]])]), 1161119L)
  expect_equal(sum(!is.na(assigned[["service"]])), 245L)

  linked <- dplyr::filter(people, !is.na(.data[["service"]]))
  expect_equal(nrow(linked), 248L)
  expect_equal(sum(linked[["minutes"]]), 1173471L)
  expect_equal(sum(utils::head(sort(linked[["minutes"]], decreasing = TRUE), 50L)), 840548L)

  changed_service <- people[["name"]][
    tidyr::replace_na(original[["service"]], "") != tidyr::replace_na(people[["service"]], "")
  ]
  changed_decision <- people[["name"]][
    !is.na(people[["decision"]]) & people[["decision"]] %in% c("replace", "add", "withhold")
  ]
  expect_equal(changed_service, changed_decision)

  expect_equal(row_for(people, "chris murphy")[["icpsr"]], "SC142654")
  expect_equal(row_for(people, "chris murphy")[["dime_id"]], "20707")
  expect_equal(row_for(people, "evan bayh")[["voteview_id"]], "49901")
  expect_equal(row_for(people, "josh hawley")[["dime_id"]], "S8MO00160")
  expect_equal(row_for(people, "mitt romney")[["dime_id"]], "S8UT00176")
  expect_equal(row_for(people, "ilhan omar")[["dime_id"]], "H8MN05239")
})

test_that("review evidence covers all decisions and rejects stale proposals", {
  evidence <- readr::read_csv(evidence_file, show_col_types = FALSE)
  review <- readr::read_csv(
    review_file,
    col_types = readr::cols(.default = readr::col_character()),
    show_col_types = FALSE
  )

  expect_setequal(evidence[["name"]], review[["name"]])
  expect_equal(nrow(review), 14L)

  dates <- stringr::str_split_i(evidence[["archive_id"]], "_", 2L)
  expect_true(all(dates >= "20100101" & dates <= "20200801"))

  for (i in seq_len(nrow(review))) {
    if (review[["decision"]][i] %in% c("add", "replace", "withhold")) {
      nm <- review[["name"]][i]
      expect_gte(dplyr::n_distinct(dates[evidence[["name"]] == nm]), 2L)
    }
  }

  stale <- review[1L, ] |>
    dplyr::mutate(
      minutes = as.integer(.data[["minutes"]]),
      proposed_id = "not the original ID"
    )
  base <- people |>
    dplyr::select("name", "minutes", "icpsr", "presenter") |>
    dplyr::mutate(proposed_id = .data[["icpsr"]])

  expect_error(apply_review(base, stale), class = "who_review_mismatch")
})

test_that("FEC crosswalk rejects conflicts and ambiguous candidate IDs", {
  terms <- tibble::tibble(
    govtrack = 1:6,
    fec = c("A", "B|C", "D", "D", "E", "F")
  )
  proposals <- tibble::tibble(
    govtrack = 1:6,
    icpsr = as.character(1:6)
  )
  candidates <- c("A", "B", "C", "D", "E", "5")

  out <- resolve_dime_ids(proposals, terms, candidates, use_fec = TRUE)
  expect_equal(tidyr::replace_na(out, ""), c("A", "", "", "", "5", ""))

  proposals[["icpsr"]][6L] <- "A"
  expect_error(
    resolve_dime_ids(proposals, terms, candidates, use_fec = TRUE),
    class = "who_duplicate_dime_id"
  )
})

test_that("scores use their own denominators and match expected means", {
  actual <- summarize_scores(people)
  expect_equal(actual[["names"]], c(246L, 247L, 220L))
  expect_equal(actual[["minutes"]], c(939748L, 940795L, 826300L))
  expect_equal(round(actual[["mean_abs_score"]], 3L), c(0.454, 0.967, 0.971))
  expect_equal(round(actual[["minute_weighted_abs_score"]], 3L), c(0.462, 1.080, 1.001))

  trump <- row_for(people, "donald trump")
  expect_true(all(vapply(trump[names(score_labels)], is.na, logical(1))))
})

test_that("compute_ecdf_curve matches exact equal- and minute-weighted shares", {
  for (measure in names(score_labels)) {
    available <- dplyr::filter(people, !is.na(.data[[measure]]))
    for (svc in c("all", "House", "Senate")) {
      sample <- if (svc == "all") {
        available
      } else {
        dplyr::filter(available, .data[["service"]] == svc)
      }

      unweighted <- compute_ecdf_curve(sample[[measure]])
      weighted <- compute_ecdf_curve(sample[[measure]], weights = sample[["minutes"]])
      cutoffs <- c(-0.25, 0, 0.25, stats::median(sample[[measure]]))

      for (cutoff in cutoffs) {
        below <- dplyr::filter(sample, .data[[measure]] <= cutoff)
        exp_name_share <- nrow(below) / nrow(sample)
        exp_min_share <- sum(below[["minutes"]]) / sum(sample[["minutes"]])

        act_name_share <- utils::tail(unweighted[["y"]][unweighted[["x"]] <= cutoff], 1L)
        act_min_share <- utils::tail(weighted[["y"]][weighted[["x"]] <= cutoff], 1L)

        expect_equal(act_name_share, exp_name_share, tolerance = 1e-12)
        expect_equal(act_min_share, exp_min_share, tolerance = 1e-12)
      }
    }
  }
})

test_that("latest_score does not pool namesakes and rejects same-period conflicts", {
  values <- tibble::tibble(
    icpsr = c("a", "a", "b"),
    name = c("Pat", "Pat", "Pat"),
    cycle = c(2010L, 2014L, 2014L),
    score = c(0.1, NA_real_, -0.2)
  )
  result <- latest_score(values, "score", "cycle", "year")
  a_row <- dplyr::filter(result, .data[["icpsr"]] == "a")
  expect_equal(a_row[["score"]], 0.1)
  expect_equal(a_row[["year"]], 2010L)

  values[["cycle"]][2L] <- 2010L
  values[["score"]][2L] <- 0.3
  expect_error(
    latest_score(values, "score", "cycle", "year"),
    class = "who_conflicting_score"
  )
})

test_that("public helpers reject invalid argument types", {
  expect_error(build_screen_time(reviewed = "yes"))
  expect_error(build_screen_time(use_fec = NA))
  expect_error(compute_ecdf_curve(numeric(0)))
  expect_error(compute_ecdf_curve(c(1, 2), weights = c(1, -1)))
})
