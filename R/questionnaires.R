q_keys <- c("participant_private_id", "experiment_version", "tree_node_key", "repeat_key",
            "task_name")

q_ids <- function(raw) {
  tibble::tibble(
    participant_private_id = as.character(col_of(raw, "Participant Private ID")),
    experiment_version = as.character(col_of(raw, "Experiment Version")),
    tree_node_key = as.character(col_of(raw, "Tree Node Key")),
    repeat_key = as.character(col_of(raw, "Repeat Key")),
    task_name = as.character(col_of(raw, "Task Name")),
    time = as_time(col_of(raw, "UTC Timestamp"))
  )
}

is_quantised_key <- function(key) {
  !is.na(key) & (key == "quantised" | stringr::str_ends(key, "-quantised"))
}

item_from_key <- function(object, key) {
  base <- stringr::str_remove(key, "-quantised$")
  dplyr::case_when(
    key %in% c("value", "quantised") & !is.na(object) ~ object,
    is.na(object) ~ base,
    .default = paste0(object, "-", base)
  )
}

distinct_objects <- function(object, id, group = rep("", length(object))) {
  shared <- tibble::tibble(object, id, group) |>
    dplyr::filter(!is.na(object), !is.na(id)) |>
    dplyr::distinct() |>
    dplyr::count(group, object) |>
    dplyr::filter(n > 1L)
  clash <- paste(group, object) %in% paste(shared$group, shared$object) & !is.na(id)
  dplyr::if_else(clash, paste(object, id), object)
}

wide_columns <- function(cols) {
  m <- stringr::str_match(cols, stringr::regex("^(.*) (object-[0-9]+)\\s(.*)$", dotall = TRUE))
  object <- distinct_objects(stringr::str_squish(m[, 2]), m[, 3])
  suffix <- stringr::str_squish(m[, 4])
  key <- dplyr::case_when(
    suffix %in% c("Response", "Value") ~ "value",
    suffix == "Quantised" ~ "quantised",
    suffix == "Other" ~ "other",
    stringr::str_detect(suffix, ". Quantised$") ~
      suffix |> stringr::str_remove(" Quantised$") |> stringr::str_trim() |> paste0("-quantised"),
    .default = suffix
  )
  tibble::tibble(
    column = cols,
    item = dplyr::if_else(is.na(object), stringr::str_remove(cols, "-quantised$"),
                          item_from_key(object, key)),
    is_quantised = dplyr::if_else(is.na(object), stringr::str_ends(cols, "-quantised"),
                                  is_quantised_key(key))
  )
}

short_rows <- function(raw) {
  tasks <- unique(col_of(raw, "Task Name"))
  if (length(tasks) > 1L) {
    return(tasks |>
             purrr::map(\(t) short_rows(drop_empty_cols(raw[raw$`Task Name` %in% t, ]))) |>
             dplyr::bind_rows())
  }
  cols <- own_cols(names(raw), character()) |>
    stringr::str_subset(stringr::regex("(BEGIN|END) QUESTIONNAIRE$", ignore_case = TRUE),
                        negate = TRUE)
  merged <- all(is.na(col_of(raw, "Tree Node Key")))
  answered <- names(drop_empty_cols(raw[cols]))
  if (length(answered) == 0L) return(NULL)
  q_ids(raw) |>
    dplyr::bind_cols(raw[answered]) |>
    tidyr::pivot_longer(dplyr::all_of(answered), names_to = "column", values_to = "value",
                        values_drop_na = merged) |>
    dplyr::arrange(match(column, cols)) |>
    dplyr::left_join(wide_columns(cols), by = "column")
}

questionnaire_long <- function(raw, builder) {
  parts <- list()
  if (builder %in% c("questionnaire_builder_1", "questionnaire_mixed")) {
    parts$qb1 <- q_ids(raw) |>
      dplyr::mutate(key = raw[["Question Key"]], value = raw[["Response"]]) |>
      dplyr::filter(!is.na(key), !is_marker(key)) |>
      dplyr::mutate(item = stringr::str_remove(key, "-quantised$"),
                    is_quantised = stringr::str_ends(key, "-quantised"))
  }
  if (builder %in% c("questionnaire_builder_2", "questionnaire_mixed")) {
    parts$qb2 <- q_ids(raw) |>
      dplyr::mutate(type = col_of(raw, "Response Type"),
                    question_key = col_of(raw, "Question Key"),
                    object = as.character(col_of(raw, "Object Name")),
                    object_id = as.character(col_of(raw, "Object ID")),
                    key = raw[["Key"]],
                    value = raw[["Response"]]) |>
      dplyr::filter(type %in% "response", is.na(question_key)) |>
      dplyr::mutate(object = distinct_objects(object, object_id, task_name)) |>
      dplyr::mutate(item = item_from_key(object, key), is_quantised = is_quantised_key(key))
  }
  if (builder %in% c("questionnaire_builder_1_wide", "questionnaire_builder_2_wide")) {
    parts$short <- short_rows(raw)
  }
  long <- bind(parts)
  if (is.null(long)) return(NULL)
  long |>
    dplyr::select(dplyr::all_of(q_keys), time, item, is_quantised, value) |>
    merge_quantised()
}

merge_quantised <- function(long) {
  keys <- c(q_keys, "item")
  long <- long |>
    dplyr::mutate(occ = dplyr::row_number(), .by = c(dplyr::all_of(keys), is_quantised))
  answers <- long |> dplyr::filter(!is_quantised) |> dplyr::select(-is_quantised)
  quantised <- long |>
    dplyr::filter(is_quantised) |>
    dplyr::select(dplyr::all_of(keys), occ, quantised = value, quantised_time = time)
  answers |>
    dplyr::full_join(quantised, by = c(keys, "occ")) |>
    dplyr::mutate(time = dplyr::coalesce(time, quantised_time)) |>
    dplyr::select(dplyr::all_of(keys), response = value, quantised, time)
}

#' Questionnaire answers with one row per participant
#'
#' Turns the questionnaire answers of [read_gorilla()] into a wide table with
#' one row per participant and one column per item. Items with a quantised
#' value, such as the position of the chosen option in a dropdown or a
#' Likert scale, get a second column ending in `_quantised`.
#'
#' Questionnaires from Questionnaire Builder 1 and 2, downloaded in long or
#' short format, give the same columns. An item that appears in more than
#' one questionnaire gets the questionnaire name as a prefix. Objects of
#' Questionnaire Builder 2 that share a name within a questionnaire, such as
#' several objects left with the default name `Rating Scale`, are different
#' questions and get their object ID as a suffix, as in
#' `rating_scale_object_29`. If a
#' participant answered the same item more than once, for example after
#' repeating a node or when a questionnaire is used twice in the experiment,
#' the later answers go into columns ending in `__2`, `__3` and so on. Cleaned
#' item names never contain a double underscore, so these columns cannot be
#' confused with items whose names end in a number.
#'
#' If you merge questionnaires in the short format, 'Gorilla' puts the node
#' before the name of each question and leaves out the questionnaire name.
#' The columns then start with the node, as in `questionnaire_ab12_age`. If you
#' download the short format without the object IDs, every column of the file
#' is an item of its own, also the quantised values.
#'
#' @param x A `gorilla_data` object from [read_gorilla()].
#' @param task Names of the questionnaires to include, as in the `task_name`
#'   column. All by default.
#' @param quantised Add the `_quantised` columns.
#'
#' @return A tibble with `participant_private_id` and one column per item,
#'   sorted by participant. Column names are converted to snake case.
#'
#' @examples
#' g <- read_gorilla(gorilla_example())
#' gorilla_wide(g)
#' @export
gorilla_wide <- function(x, task = NULL, quantised = TRUE) {
  check_gorilla(x)
  check_names(task, "task")
  check_flag(quantised, "quantised")
  q <- x$questionnaires
  if (is.null(q)) stop("The data contain no questionnaires.", call. = FALSE)
  q <- keep_tasks(q, task, "questionnaire") |>
    dplyr::select(participant_private_id, task_name, item, response, quantised, time)
  shared <- q |>
    dplyr::distinct(task_name, item) |>
    dplyr::count(item) |>
    dplyr::filter(n > 1L) |>
    dplyr::pull(item)
  q <- q |>
    dplyr::mutate(column = dplyr::if_else(item %in% shared,
                                          paste(task_name, item, sep = "_"), item))
  columns <- unique(q$column)
  q <- q |>
    dplyr::arrange(time) |>
    dplyr::mutate(occ = dplyr::row_number(), .by = c(participant_private_id, column)) |>
    dplyr::arrange(match(column, columns), occ)
  if (any(q$occ > 1L)) {
    repeated <- unique(q$column[q$occ > 1L])
    message("Some participants answered ", plural(length(repeated), "item"),
            " more than once; later answers are in columns ending in __2, __3 and so on: ",
            first_few(repeated))
  }
  clean <- c("participant_private_id", columns) |> clean_names() |> utils::tail(-1L)
  q <- q |>
    dplyr::mutate(name = paste0(clean[match(column, columns)],
                                dplyr::if_else(occ > 1L, paste0("__", occ), "")))
  out <- q |>
    tidyr::pivot_wider(id_cols = participant_private_id, names_from = name,
                       values_from = response) |>
    dplyr::arrange(participant_private_id) |>
    dplyr::mutate(dplyr::across(-participant_private_id, convert_value))
  if (!quantised || all(is.na(q$quantised))) return(out)
  quant <- q |>
    dplyr::filter(!is.na(quantised)) |>
    tidyr::pivot_wider(id_cols = participant_private_id, names_from = name,
                       values_from = quantised)
  scored <- names(quant)[-1L]
  suffixed <- c(names(out), paste0(scored, "_quantised")) |>
    make.unique(sep = "_") |>
    utils::tail(length(scored))
  names(quant)[-1L] <- suffixed
  order <- names(out)[-1L] |> purrr::map(\(n) c(n, suffixed[scored == n])) |> unlist()
  out |>
    dplyr::left_join(quant, by = "participant_private_id") |>
    dplyr::select(participant_private_id, dplyr::all_of(order))
}
