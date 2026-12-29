# Pure helpers to link Stanford screen-time totals to federal service records,
# Voteview NOMINATE scores, and DIME CFscores.

# 1. Read and validate screen-time population and manual crosswalk ---

fix_latin1_cp1252 <- function(x) {
  checkmate::assert_character(x)
  # One Stanford name (nikol švantnerová) was decoded as Latin-1 in the archived
  # crosswalk, leaving C1 control byte U+009A instead of U+0161.
  raw_latin1 <- iconv(x, from = "UTF-8", to = "latin1")
  iconv(raw_latin1, from = "Windows-1252", to = "UTF-8")
}

read_screen_time <- function(
  tv_path = sctvna_file,
  links_path = crosswalk_file
) {
  checkmate::assert_file_exists(tv_path)
  checkmate::assert_file_exists(links_path)

  tv <- readr::read_csv(
    tv_path,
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
    dplyr::mutate(minutes = as.integer(.data[["minutes"]]))

  links <- readr::read_csv(
    links_path,
    col_types = readr::cols(
      icpsr = readr::col_character(),
      name = readr::col_character(),
      minutes = readr::col_number()
    ),
    show_col_types = FALSE
  ) |>
    dplyr::mutate(
      name = fix_latin1_cp1252(.data[["name"]]),
      icpsr = stringr::str_trim(.data[["icpsr"]]),
      icpsr = dplyr::na_if(.data[["icpsr"]], ""),
      minutes = as.integer(.data[["minutes"]])
    )

  proposed_ids <- stats::na.omit(links[["icpsr"]])
  if (anyDuplicated(proposed_ids)) {
    cli::cli_abort(
      "Multiple screen names share a proposed ID.",
      class = "who_duplicate_id"
    )
  }
  if (anyDuplicated(tv[["name"]]) || anyDuplicated(links[["name"]])) {
    cli::cli_abort(
      "Expected unique screen names.",
      class = "who_duplicate_name"
    )
  }

  tv_keys <- dplyr::mutate(tv, in_tv = TRUE)
  link_keys <- dplyr::mutate(links, in_links = TRUE)

  people <- dplyr::full_join(
    tv_keys,
    link_keys,
    by = c("name", "minutes"),
    relationship = "one-to-one"
  ) |>
    dplyr::mutate(
      in_tv = tidyr::replace_na(.data[["in_tv"]], FALSE),
      in_links = tidyr::replace_na(.data[["in_links"]], FALSE)
    )

  if (!identical(people[["in_tv"]] & people[["in_links"]], is.na(people[["presenter"]]))) {
    cli::cli_abort(
      "Check nonpresenter names and minutes against Stanford.",
      class = "who_population_mismatch"
    )
  }
  if (any(!people[["in_tv"]]) || anyNA(people[["minutes"]])) {
    cli::cli_abort(
      "An assignment has no Stanford record.",
      class = "who_orphan_assignment"
    )
  }

  people |>
    dplyr::select("name", "presenter", "minutes", "icpsr") |>
    dplyr::arrange(dplyr::desc(.data[["minutes"]]), .data[["name"]])
}

apply_review <- function(people, review) {
  checkmate::assert_data_frame(people)
  checkmate::assert_data_frame(review)

  if (anyDuplicated(people[["name"]])) {
    cli::cli_abort(
      "Review does not match the archived proposals: duplicate names.",
      class = "who_review_mismatch"
    )
  }

  review_clean <- review |>
    dplyr::select(-dplyr::any_of("reason")) |>
    dplyr::mutate(
      minutes = as.integer(.data[["minutes"]]),
      in_review = TRUE
    )

  result <- dplyr::full_join(
    dplyr::mutate(people, in_people = TRUE),
    review_clean,
    by = c("name", "minutes", "proposed_id"),
    relationship = "one-to-one"
  ) |>
    dplyr::mutate(
      in_people = tidyr::replace_na(.data[["in_people"]], FALSE),
      in_review = tidyr::replace_na(.data[["in_review"]], FALSE)
    )

  if (any(!result[["in_people"]])) {
    cli::cli_abort(
      "Review does not match the archived proposals.",
      class = "who_review_mismatch"
    )
  }

  selected <- result[["in_review"]]
  decision <- result[["decision"]]
  valid_decisions <- c("add", "replace", "withhold", "unresolved")
  change <- !is.na(decision) & decision %in% c("add", "replace")

  invalid <- any(selected & !(decision %in% valid_decisions)) ||
    any(selected & !is.na(result[["presenter"]])) ||
    any(!is.na(decision) & decision == "add" & !is.na(result[["proposed_id"]])) ||
    any(
      !is.na(decision) &
        decision %in% c("replace", "withhold") &
        is.na(result[["proposed_id"]])
    ) ||
    !identical(change, !is.na(result[["reviewed_id"]]))

  if (invalid) {
    cli::cli_abort(
      "Invalid review decision.",
      class = "who_invalid_review"
    )
  }

  result <- result |>
    dplyr::mutate(
      icpsr = dplyr::case_when(
        .data[["decision"]] %in% c("add", "replace") ~ .data[["reviewed_id"]],
        .data[["decision"]] == "withhold" ~ NA_character_,
        .default = .data[["icpsr"]]
      )
    )

  if (anyDuplicated(stats::na.omit(result[["icpsr"]]))) {
    cli::cli_abort(
      "Two names use the same ID after review.",
      class = "who_duplicate_id"
    )
  }

  result |>
    dplyr::select(-"in_people", -"in_review", -"reviewed_id") |>
    dplyr::arrange(dplyr::desc(.data[["minutes"]]), .data[["name"]])
}

# 2. Read DIME campaigns and normalize roster names ---

read_dime <- function(
  legacy_path = dime_legacy_file,
  current_path = dime_current_file
) {
  checkmate::assert_file_exists(legacy_path)
  checkmate::assert_file_exists(current_path)

  old <- readr::read_csv(
    legacy_path,
    col_select = c(
      "cycle",
      "ICPSR2",
      "seat",
      "recipient.cfscore",
      "contributor.cfscore"
    ),
    col_types = readr::cols(
      cycle = readr::col_integer(),
      ICPSR2 = readr::col_character(),
      seat = readr::col_character(),
      recipient.cfscore = readr::col_double(),
      contributor.cfscore = readr::col_double()
    ),
    show_col_types = FALSE
  ) |>
    dplyr::rename(
      recipient_cfscore = "recipient.cfscore",
      contributor_cfscore = "contributor.cfscore"
    )

  new <- readr::read_csv(
    current_path,
    col_select = c(
      "cycle",
      "ICPSR2",
      "seat",
      "recipient_cfscore",
      "contributor_cfscore"
    ),
    col_types = readr::cols(
      cycle = readr::col_integer(),
      ICPSR2 = readr::col_character(),
      seat = readr::col_character(),
      recipient_cfscore = readr::col_double(),
      contributor_cfscore = readr::col_double()
    ),
    show_col_types = FALSE
  ) |>
    dplyr::filter(.data[["cycle"]] > 2014L)

  dplyr::bind_rows(old, new) |>
    dplyr::mutate(
      icpsr = .data[["ICPSR2"]] |>
        stringr::str_trim() |>
        stringr::str_remove("nominee$")
    )
}

name_key <- function(names_vec) {
  checkmate::assert_character(names_vec)

  cleaned <- names_vec |>
    stringr::str_split_i("\\(", 1L) |>
    stringi::stri_trans_nfkd() |>
    stringr::str_to_lower() |>
    stringr::str_replace_all("[^a-z ]", "")

  vapply(
    stringr::str_split(cleaned, "\\s+"),
    \(tokens) {
      kept <- tokens[nchar(tokens) > 1L & !(tokens %in% c("jr", "sr"))]
      paste(kept, collapse = " ")
    },
    character(1)
  )
}

roster_names <- function(terms, members, by_bio) {
  official <- members |>
    dplyr::filter(!is.na(.data[["bioguide_id"]])) |>
    dplyr::distinct(.data[["bioguide_id"]], .data[["bioname"]]) |>
    dplyr::inner_join(by_bio, by = "bioguide_id")

  parts <- stringr::str_split_fixed(official[["bioname"]], ", ", 3L)
  first_token <- stringr::str_split_i(parts[, 2L], "\\s+", 1L)

  official_aliases <- official |>
    dplyr::mutate(
      formal = paste(parts[, 2L], parts[, 1L]),
      brief = paste(first_token, parts[, 1L])
    ) |>
    dplyr::select("govtrack", "formal", "brief")

  roster <- terms |>
    dplyr::distinct(.data[["govtrack"]], .data[["full_name"]], .data[["title"]])

  aliases <- dplyr::left_join(roster, official_aliases, by = "govtrack") |>
    tidyr::pivot_longer(
      cols = -"govtrack",
      names_to = "source",
      values_to = "alias"
    ) |>
    dplyr::filter(!is.na(.data[["alias"]])) |>
    dplyr::mutate(key = name_key(.data[["alias"]])) |>
    dplyr::distinct(.data[["key"]], .data[["govtrack"]])

  aliases |>
    dplyr::summarise(
      govtrack_pool = list(unique(.data[["govtrack"]])),
      .by = "key"
    )
}

fec_links <- function(terms) {
  terms |>
    dplyr::filter(!is.na(.data[["fec"]]), .data[["fec"]] != "") |>
    dplyr::select("govtrack", "fec") |>
    tidyr::separate_longer_delim("fec", delim = "|") |>
    dplyr::distinct(.data[["govtrack"]], .data[["fec"]]) |>
    dplyr::add_count(.data[["fec"]], name = "n_fec") |>
    dplyr::filter(.data[["n_fec"]] == 1L) |>
    dplyr::select("govtrack", "fec")
}

resolve_dime_ids <- function(matches, terms, candidate_ids, use_fec = TRUE) {
  checkmate::assert_data_frame(matches)
  checkmate::assert_data_frame(terms)
  checkmate::assert_character(candidate_ids)
  checkmate::assert_flag(use_fec)

  linked <- !is.na(matches[["govtrack"]])
  direct <- dplyr::if_else(
    linked & matches[["icpsr"]] %in% candidate_ids,
    matches[["icpsr"]],
    NA_character_
  )

  ids <- direct
  if (use_fec) {
    unique_fec <- fec_links(terms) |>
      dplyr::filter(.data[["fec"]] %in% candidate_ids) |>
      dplyr::add_count(.data[["govtrack"]], name = "n_govtrack") |>
      dplyr::filter(.data[["n_govtrack"]] == 1L) |>
      dplyr::select("govtrack", "fec")

    fallback <- dplyr::left_join(
      tibble::tibble(govtrack = matches[["govtrack"]]),
      unique_fec,
      by = "govtrack"
    )[["fec"]]
    ids <- dplyr::coalesce(ids, fallback)
  }

  if (anyDuplicated(stats::na.omit(ids))) {
    cli::cli_abort(
      "Multiple matches use the same DIME candidate ID.",
      class = "who_duplicate_dime_id"
    )
  }
  ids
}

# 3. Link assigned IDs to federal service terms and latest scores ---

link_service <- function(assigned, terms, members) {
  roles <- terms |>
    dplyr::summarise(
      office_pattern = paste(sort(unique(.data[["office"]])), collapse = ","),
      service_bioguide = dplyr::first(stats::na.omit(.data[["bioguide_id"]])),
      .by = "govtrack"
    ) |>
    dplyr::mutate(service = unname(office_labels[.data[["office_pattern"]]]))

  if (anyNA(roles[["service"]])) {
    unknown <- roles[["office_pattern"]][is.na(roles[["service"]])]
    cli::cli_abort(
      "Unlabeled service patterns: {.val {unique(unknown)}}.",
      class = "who_unlabeled_office"
    )
  }

  by_bio <- terms |>
    dplyr::filter(!is.na(.data[["bioguide_id"]])) |>
    dplyr::distinct(.data[["bioguide_id"]], .data[["govtrack"]])

  by_fec <- fec_links(terms) |>
    dplyr::rename(fec_govtrack = "govtrack")

  vote_records <- members |>
    dplyr::filter(.data[["icpsr"]] %in% assigned[["icpsr"]]) |>
    dplyr::distinct(.data[["icpsr"]], .data[["bioname"]], .data[["bioguide_id"]])

  proposed <- assigned |>
    dplyr::left_join(vote_records, by = "icpsr", relationship = "one-to-one") |>
    dplyr::left_join(
      dplyr::rename(by_bio, bio_govtrack = "govtrack"),
      by = "bioguide_id"
    ) |>
    dplyr::left_join(by_fec, by = c("icpsr" = "fec")) |>
    dplyr::mutate(
      candidate_govtrack = dplyr::coalesce(
        .data[["bio_govtrack"]],
        .data[["fec_govtrack"]]
      ),
      # The President row for Donald Trump has no Bioguide ID in either file.
      candidate_govtrack = dplyr::if_else(
        .data[["icpsr"]] == "99912" &
          !is.na(.data[["bioname"]]) &
          .data[["bioname"]] == "TRUMP, Donald John",
        412733L,
        .data[["candidate_govtrack"]]
      ),
      key = name_key(.data[["name"]])
    )

  candidates <- roster_names(terms, members, by_bio)
  proposed <- dplyr::left_join(proposed, candidates, by = "key")

  pool_len <- lengths(proposed[["govtrack_pool"]])
  linked <- purrr::map2_lgl(
    proposed[["govtrack_pool"]],
    proposed[["candidate_govtrack"]],
    \(pool, person) {
      !is.na(person) && length(pool) == 1L && identical(as.integer(pool), as.integer(person))
    }
  )

  proposed <- proposed |>
    dplyr::mutate(
      status = dplyr::case_when(
        linked ~ "Roster match",
        !is.na(.data[["candidate_govtrack"]]) & pool_len > 1L ~ "Ambiguous name",
        !is.na(.data[["candidate_govtrack"]]) ~ "Name mismatch",
        .default = "No term for proposed ID"
      ),
      govtrack = dplyr::if_else(linked, as.integer(.data[["candidate_govtrack"]]), NA_integer_)
    ) |>
    dplyr::left_join(
      dplyr::select(roles, "govtrack", "service", "service_bioguide"),
      by = "govtrack"
    ) |>
    dplyr::mutate(
      bioguide_id = .data[["service_bioguide"]],
      voteview_id = dplyr::if_else(
        linked & !is.na(.data[["bioname"]]),
        .data[["icpsr"]],
        NA_character_
      )
    )

  # Fill Voteview ID via Bioguide when linkage came from an FEC candidate ID.
  missing_vv <- linked & is.na(proposed[["voteview_id"]])
  if (any(missing_vv)) {
    available <- members |>
      dplyr::filter(.data[["bioguide_id"]] %in% proposed[["bioguide_id"]][missing_vv]) |>
      dplyr::distinct(.data[["bioguide_id"]], .data[["icpsr"]])

    if (anyDuplicated(available[["bioguide_id"]])) {
      cli::cli_abort(
        "Ambiguous Voteview ID for a roster member.",
        class = "who_ambiguous_voteview"
      )
    }

    fallback_vv <- dplyr::left_join(
      tibble::tibble(bioguide_id = proposed[["bioguide_id"]]),
      dplyr::rename(available, fallback_vv = "icpsr"),
      by = "bioguide_id"
    )[["fallback_vv"]]

    proposed[["voteview_id"]] <- dplyr::if_else(
      missing_vv,
      fallback_vv,
      proposed[["voteview_id"]]
    )
  }

  vv_bionames <- members |>
    dplyr::distinct(.data[["icpsr"]], .keep_all = TRUE) |>
    dplyr::select(voteview_id = "icpsr", resolved_bioname = "bioname")

  proposed <- proposed |>
    dplyr::left_join(vv_bionames, by = "voteview_id") |>
    dplyr::mutate(bioname = .data[["resolved_bioname"]]) |>
    dplyr::select(
      "icpsr",
      "name",
      "bioname",
      "bioguide_id",
      "status",
      "govtrack",
      "service",
      "voteview_id"
    )

  if (anyDuplicated(stats::na.omit(proposed[["govtrack"]]))) {
    cli::cli_abort(
      "Two screen names map to one roster member.",
      class = "who_duplicate_roster_member"
    )
  }
  proposed
}

latest_score <- function(records, measure, period, label) {
  checkmate::assert_data_frame(records)
  checkmate::assert_string(measure)
  checkmate::assert_string(period)
  checkmate::assert_string(label)

  scores <- records |>
    dplyr::filter(!is.na(.data[[measure]])) |>
    dplyr::mutate(max_period = max(.data[[period]]), .by = "icpsr") |>
    dplyr::filter(.data[[period]] == .data[["max_period"]]) |>
    dplyr::distinct(.data[["icpsr"]], .data[[period]], .data[[measure]])

  if (anyDuplicated(scores[["icpsr"]])) {
    cli::cli_abort(
      "Conflicting {.field {measure}} in the same {.field {period}}.",
      class = "who_conflicting_score"
    )
  }

  dplyr::rename(scores, !!label := dplyr::all_of(period))
}

build_screen_time <- function(reviewed = TRUE, use_fec = TRUE) {
  checkmate::assert_flag(reviewed)
  checkmate::assert_flag(use_fec)

  people <- read_screen_time() |>
    dplyr::mutate(proposed_id = .data[["icpsr"]])

  if (reviewed) {
    review <- readr::read_csv(
      review_file,
      col_types = readr::cols(
        name = readr::col_character(),
        minutes = readr::col_integer(),
        proposed_id = readr::col_character(),
        decision = readr::col_character(),
        reviewed_id = readr::col_character(),
        reason = readr::col_character()
      ),
      show_col_types = FALSE
    )
    people <- apply_review(people, review)
  } else {
    people[["decision"]] <- NA_character_
  }

  members <- readr::read_csv(
    voteview_file,
    col_select = c("congress", "icpsr", "bioname", "bioguide_id", "nominate_dim1"),
    col_types = readr::cols(
      congress = readr::col_integer(),
      icpsr = readr::col_character(),
      bioname = readr::col_character(),
      bioguide_id = readr::col_character(),
      nominate_dim1 = readr::col_double()
    ),
    show_col_types = FALSE
  )

  terms <- readr::read_csv(
    terms_file,
    col_types = readr::cols(
      govtrack = readr::col_integer(),
      bioguide_id = readr::col_character(),
      fec = readr::col_character(),
      full_name = readr::col_character(),
      title = readr::col_character(),
      office = readr::col_character(),
      start = readr::col_character(),
      end = readr::col_character()
    ),
    show_col_types = FALSE
  )

  assigned <- people |>
    dplyr::filter(!is.na(.data[["icpsr"]])) |>
    dplyr::select("icpsr", "name")

  matches <- link_service(assigned, terms, members)

  campaigns <- read_dime() |>
    dplyr::filter(.data[["icpsr"]] %in% union(assigned[["icpsr"]], fec_links(terms)[["fec"]]))

  committee_seats <- c("federal:committee", "state:committee", "federal:527")
  candidacies <- campaigns |>
    dplyr::filter(!(.data[["seat"]] %in% committee_seats))

  unknown <- !(matches[["icpsr"]] %in% members[["icpsr"]]) & is.na(matches[["govtrack"]])
  matches <- matches |>
    dplyr::mutate(
      status = dplyr::case_when(
        unknown & .data[["icpsr"]] %in% candidacies[["icpsr"]] ~ "DIME only",
        unknown & .data[["icpsr"]] %in% campaigns[["icpsr"]] ~ "Committee",
        unknown ~ "ID not found",
        .default = .data[["status"]]
      ),
      dime_id = resolve_dime_ids(matches, terms, candidacies[["icpsr"]], use_fec = use_fec)
    )

  vote_rows <- members |>
    dplyr::filter(.data[["icpsr"]] %in% stats::na.omit(matches[["voteview_id"]]))
  dime_rows <- candidacies |>
    dplyr::filter(.data[["icpsr"]] %in% stats::na.omit(matches[["dime_id"]]))

  vv_latest <- latest_score(vote_rows, "nominate_dim1", "congress", "congress") |>
    dplyr::rename(voteview_id = "icpsr")
  rec_latest <- latest_score(dime_rows, "recipient_cfscore", "cycle", "recipient_cycle") |>
    dplyr::rename(dime_id = "icpsr")
  con_latest <- latest_score(dime_rows, "contributor_cfscore", "cycle", "contributor_cycle") |>
    dplyr::rename(dime_id = "icpsr")

  matches <- matches |>
    dplyr::left_join(vv_latest, by = "voteview_id", relationship = "many-to-one") |>
    dplyr::left_join(rec_latest, by = "dime_id", relationship = "many-to-one") |>
    dplyr::left_join(con_latest, by = "dime_id", relationship = "many-to-one")

  out <- people |>
    dplyr::left_join(matches, by = c("name", "icpsr"), relationship = "one-to-one") |>
    dplyr::mutate(
      status = dplyr::case_when(
        !is.na(.data[["presenter"]]) ~ "Presenter",
        !is.na(.data[["decision"]]) & .data[["decision"]] == "withhold" ~ "Conflicting evidence",
        is.na(.data[["icpsr"]]) ~ "No proposed ID",
        .default = .data[["status"]]
      )
    )

  if (reviewed) {
    accepted <- !is.na(out[["decision"]]) & out[["decision"]] %in% c("add", "replace")
    rejected <- !is.na(out[["decision"]]) & out[["decision"]] %in% c("withhold", "unresolved")
    if (any(accepted & is.na(out[["service"]])) || any(rejected & !is.na(out[["service"]]))) {
      cli::cli_abort(
        "Review decisions and roster links disagree.",
        class = "who_review_link_disagreement"
      )
    }
  }

  # Preserve the original proposed ID in icpsr even when review changed or withheld it.
  out <- out |>
    dplyr::mutate(icpsr = .data[["proposed_id"]]) |>
    dplyr::select(-"proposed_id")

  if (!identical(out[["minutes"]], people[["minutes"]]) || anyNA(out[["status"]])) {
    cli::cli_abort(
      "Lost screen minutes or unfinished links.",
      class = "who_build_integrity"
    )
  }

  out |>
    dplyr::mutate(
      govtrack = as.integer(.data[["govtrack"]]),
      congress = as.integer(.data[["congress"]]),
      recipient_cycle = as.integer(.data[["recipient_cycle"]]),
      contributor_cycle = as.integer(.data[["contributor_cycle"]])
    )
}

# 4. Summary and formatting helpers ---

display_name <- function(names_vec) {
  checkmate::assert_character(names_vec)
  titled <- stringr::str_to_title(names_vec)
  stringr::str_replace_all(
    titled,
    "\\bMc([a-z])",
    \(m) paste0("Mc", toupper(stringr::str_sub(m, 3L, 3L)))
  )
}

summarize_service <- function(people) {
  checkmate::assert_data_frame(people)

  assigned <- people |>
    dplyr::filter(!is.na(.data[["icpsr"]]) | !is.na(.data[["service"]])) |>
    dplyr::mutate(
      service_group = dplyr::case_when(
        is.na(.data[["service"]]) ~ "Unclassified",
        .data[["service"]] %in% names(chamber_labels) ~ unname(chamber_labels[.data[["service"]]]),
        .default = .data[["service"]]
      )
    )

  totals <- assigned |>
    dplyr::summarise(
      names = dplyr::n(),
      minutes = sum(.data[["minutes"]]),
      .by = "service_group"
    )

  matched <- totals |>
    dplyr::filter(.data[["service_group"]] != "Unclassified") |>
    dplyr::arrange(dplyr::desc(.data[["minutes"]]))

  unclassified <- totals |>
    dplyr::filter(.data[["service_group"]] == "Unclassified")

  dplyr::bind_rows(matched, unclassified)
}

summarize_scores <- function(people) {
  checkmate::assert_data_frame(people)

  purrr::imap(
    score_labels,
    \(label, measure) {
      sample <- dplyr::filter(people, !is.na(.data[[measure]]))
      distance <- abs(sample[[measure]])
      tibble::tibble(
        score = label,
        names = nrow(sample),
        minutes = sum(sample[["minutes"]]),
        mean_abs_score = mean(distance),
        minute_weighted_abs_score = sum(distance * sample[["minutes"]]) / sum(sample[["minutes"]])
      )
    }
  ) |>
    purrr::list_rbind()
}

compute_ecdf_curve <- function(values, weights = NULL) {
  checkmate::assert_numeric(values, any.missing = FALSE, min.len = 1)
  if (is.null(weights)) {
    weights <- rep(1, length(values))
  }
  checkmate::assert_numeric(weights, len = length(values), lower = 0, any.missing = FALSE)

  tibble::tibble(x = values, w = as.numeric(weights)) |>
    dplyr::summarise(w = sum(.data[["w"]]), .by = "x") |>
    dplyr::arrange(.data[["x"]]) |>
    dplyr::mutate(y = cumsum(.data[["w"]]) / sum(.data[["w"]])) |>
    dplyr::select("x", "y")
}
