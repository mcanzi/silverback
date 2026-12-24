clean_names <- function(x) {
  x <- x |>
    stringr::str_trim() |>
    stringr::str_to_lower() |>
    stringr::str_replace_all("\\W+", "_") |>
    stringr::str_replace_all("_+", "_") |>
    stringr::str_remove_all("^_|_$")
  x[x == ""] <- "x"
  make.unique(x, sep = "_")
}

bind <- function(dfs) {
  out <- dplyr::bind_rows(dfs)
  if (nrow(out) == 0L) NULL else out
}

col_of <- function(d, ...) {
  for (col in c(...)) if (col %in% names(d)) return(d[[col]])
  rep(NA, nrow(d))
}

number_pattern <- "^-?[0-9]+(\\.[0-9]+)?([eE][-+][0-9]+)?$"
code_pattern <- "^-?(0[0-9]|[0-9]{16})"

convert_value <- function(v) {
  if (!is.character(v)) return(v)
  v[v %in% c("", "NA")] <- NA_character_
  distinct <- unique(v[!is.na(v)])
  if (length(distinct) == 0L) return(rep(NA, length(v)))
  if (!all(stringr::str_detect(distinct, number_pattern)) ||
      any(stringr::str_detect(distinct, code_pattern))) return(v)
  num <- as.numeric(distinct)
  if (anyDuplicated(num)) return(v)
  whole <- !any(stringr::str_detect(distinct, "[.eE]")) && all(abs(num) < .Machine$integer.max)
  if (whole) as.integer(v) else as.numeric(v)
}

convert_types <- function(df, keep = character()) {
  df |>
    dplyr::mutate(
      dplyr::across(!dplyr::any_of(keep), convert_value),
      dplyr::across(dplyr::any_of(keep), as.character)
    )
}

drop_empty_cols <- function(df, keep = character()) {
  filled <- purrr::map_lgl(df, \(v) !all(is.na(v)))
  df[filled | names(df) %in% keep]
}

read_bytes <- function(file) {
  size <- file.size(file)
  if (size > .Machine$integer.max) {
    stop(basename(file), " is larger than 2 GB, the most that can be read. Download one file per ",
         "node of the experiment instead.", call. = FALSE)
  }
  readBin(file, "raw", size)
}

files_with <- function(rows, file) {
  rep_len(file, length(rows))[which(rows)] |> basename() |> unique() |> first_few(3L)
}

plural <- function(n, word) {
  paste0(format(n, big.mark = ","), " ", word, if (n != 1L) "s")
}

first_few <- function(v, n = 5L) {
  paste0(v |> utils::head(n) |> paste(collapse = ", "), if (length(v) > n) ", ...")
}

counts <- function(n) paste(names(n), n, sep = ": ", collapse = ", ")

keep_tasks <- function(df, task, what) {
  if (is.null(task)) return(df)
  unknown <- setdiff(task, df$task_name)
  if (length(unknown)) {
    stop("Unknown ", what, ": ", paste(unknown, collapse = ", "), call. = FALSE)
  }
  df[df$task_name %in% task, ]
}

as_num <- function(v) {
  if (is.character(v)) {
    v <- chartr(",", ".", v)
    v[!stringr::str_detect(v, number_pattern)] <- NA
  }
  as.numeric(v)
}

as_flag <- function(v) {
  as_num(v) != 0
}

as_time <- function(ms) {
  (as_num(ms) / 1000) |> as.POSIXct(origin = "1970-01-01", tz = "UTC")
}

is_marker <- function(v) {
  !is.na(v) & stringr::str_detect(v, "^(BEGIN|END)( TASK| QUESTIONNAIRE| OF FILE)?$")
}

id_cols <- c("participant_public_id", "participant_private_id",
             "participant_external_session_id", "participant_completion_code",
             "schedule_id", "tree_node_key", "repeat_key", "room_id")

add_missing <- function(df, cols) {
  missing <- setdiff(cols, names(df))
  df[missing] <- NA_character_
  df
}

repeated_files <- function(meta) {
  keys <- c("participant_private_id", "experiment_version", "tree_node_key", "repeat_key",
            "task_name")
  if (is.null(meta)) return(character())
  meta |>
    add_missing(keys) |>
    dplyr::distinct(dplyr::pick(dplyr::all_of(keys)), path) |>
    dplyr::filter(dplyr::n() > 1L, .by = dplyr::all_of(keys)) |>
    dplyr::pull(path) |>
    basename() |>
    unique()
}

check_flag <- function(x, arg) {
  if (!is.logical(x) || length(x) != 1L || is.na(x)) {
    stop("`", arg, "` must be TRUE or FALSE.", call. = FALSE)
  }
}

check_number <- function(x, arg, min, max = Inf) {
  if (!is.numeric(x) || length(x) != 1L || is.na(x) || x < min || x > max) {
    range <- if (is.finite(max)) paste0(" between ", min, " and ", max) else
      paste0(" of at least ", min)
    stop("`", arg, "` must be a single number", range, ".", call. = FALSE)
  }
}

check_names <- function(x, arg) {
  if (!is.null(x) && !is.character(x)) {
    stop("`", arg, "` must be a character vector or NULL.", call. = FALSE)
  }
}
