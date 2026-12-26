meta_cols <- c(
  "Event Index", "UTC Timestamp", "UTC Date and Time", "UTC Date", "Local Timestamp",
  "Local Timezone", "Local Date and Time", "Local Date", "Experiment ID", "Experiment Version",
  "Tree Node Key", "Repeat Key", "Schedule ID", "Participant Public ID",
  "Participant Private ID", "Participant Starting Group", "Participant Status",
  "Participant Completion Code", "Participant External Session ID",
  "Participant Device Type", "Participant Device", "Participant OS",
  "Participant Browser", "Participant Monitor Size", "Participant Viewport Size",
  "Checkpoint", "Room ID", "Room Order", "Task Name", "Task Version",
  "Randomise questionnaire elements?"
)

tb1_cols <- c(
  "Spreadsheet", "Spreadsheet Name", "Spreadsheet Row", "Trial Number",
  "Screen Number", "Screen Name", "Zone Name", "Zone Type", "Reaction Time",
  "Reaction Onset", "Response Type", "Response", "Attempt", "Correct",
  "Incorrect", "Dishonest", "X Coordinate", "Y Coordinate", "Timed Out"
)

node_types <- c("randomiser", "branch", "checkpoint", "order", "counterbalance", "repeat",
                "switch", "delay", "quota", "redirect", "reject", "allocator")
node_col_pattern <- paste0("^(", paste(node_types, collapse = "|"), ")-[a-z0-9]{4}(-\\S+)?$")

label_cols <- c("task_name", "spreadsheet", "current_spreadsheet", "manipulation_spreadsheet",
                "display", "screen", "screen_name", "object_name", "zone_name")

#' Read Gorilla exports
#'
#' Reads the CSV or Excel files downloaded from the Data tab of the 'Gorilla'
#' Experiment Builder and sorts them into tasks, questionnaires and
#' participants. Both kinds of download are read: one file per node of the
#' experiment tree (`data_exp_12345-v6_task-ab12.csv`) and the combined files
#' (`data_exp_12345-v6_tasks.csv`, `data_exp_12345-v6_questionnaires.csv`).
#' CSV files can have commas, semicolons or tabs as separators, the three
#' kinds that 'Gorilla' offers.
#'
#' Excel files (`.xlsx`) are read with every cell as text, so they give the
#' same tables as the CSV download. Some Excel downloads store numbers as
#' numbers, though, and a code such as `007` saved that way has already lost
#' its leading zeros in the file. Download CSV files if such codes matter.
#'
#' Files from Task Builder 1 and 2 and from Questionnaire Builder 1 and 2 can
#' be mixed, and so can files from several versions of the experiment. Only
#' rows of a participant are kept, so the `END OF FILE` row at the end of each
#' file is removed. Files from nodes that no participant reached hold no data
#' and are skipped.
#'
#' @section Files saved again:
#' Files that were opened in a spreadsheet program and saved again are read
#' too, also in the Windows-1252 encoding or as Unicode text (UTF-16 with a
#' byte order mark, as Excel saves it). A file that is not UTF-8 is read as
#' Windows-1252 with a warning, because other encodings cannot always be told
#' apart from it.
#'
#' Read the files as you downloaded them if you can, because spreadsheet
#' programs also change values. Excel rounds the timestamps (`1.77E+12`), so
#' all times are wrong, which gives a warning. With European settings it
#' writes decimal commas: reaction times and the other numbers that 'Gorilla'
#' records are still read as numbers, but numbers in the columns of your own
#' spreadsheets stay text.
#'
#' @section Warnings:
#' Some problems give a warning, because the tables may not be what you
#' expect: the same participants and nodes in more than one file, as after
#' reading both kinds of download, a file as CSV and as Excel or a second copy
#' of a download; lines with the wrong number of columns or a CSV file without
#' the `END OF FILE` row, as when a file was cut off or edited by hand; rows
#' without a private ID, which are left out; rows that are exact copies of
#' another row in the same file; and a column name that appears twice in a
#' file, as when a Task Builder 1 spreadsheet has a column with the same name
#' as a column of the export.
#'
#' @section Column names and types:
#' Column names are converted to snake case: `Participant Private ID`
#' becomes `participant_private_id`, `Spreadsheet: Speaker` becomes
#' `spreadsheet_speaker` and `Store: Alter` becomes `store_alter`. Spreadsheet
#' columns from Task Builder 1, which have no prefix in the export, get the
#' same `spreadsheet_` prefix. Outcomes of nodes are in columns such as
#' `randomiser-ab12`, the type of the node and its key of four letters or
#' digits. A spreadsheet column or question with a name of that kind, such as
#' `order-list`, is taken for one.
#'
#' A column becomes numeric only if every value in it is a number and no value
#' would change. Codes with leading zeros (`007`), codes such as `1E2`, codes
#' such as `1.10` beside `1.1`, numbers of more than 15 digits and response
#' keys such as `T` and `F` stay text. The text `NA` is read as a missing
#' value. In `tasks`, identifiers, responses and the names of tasks, displays,
#' screens, objects and zones always stay as they are.
#'
#' @param path Paths to folders, CSV or Excel files, or ZIP archives. Folders
#'   and ZIP archives are searched recursively for CSV and Excel files whose
#'   names start with `data_exp_`, the names 'Gorilla' gives its downloads.
#'   ZIP archives inside a folder are not opened. Files named directly are
#'   read whatever their name.
#' @param quiet If `TRUE`, no message about skipped files is shown.
#'
#' @return An object of class `gorilla_data`: a list with
#' \describe{
#'   \item{tasks}{All rows of all task files, one row per event, with
#'     cleaned column names, plus `builder` (the task builder that made the
#'     file) and `file` (the file the row comes from). See [gorilla_trials()]
#'     for one row per response.}
#'   \item{questionnaires}{All questionnaire answers in long format, one row
#'     per participant and item, with columns `item`, `response`,
#'     `quantised`, `time` (in UTC) and `file`. See [gorilla_wide()] for one
#'     row per participant.}
#'   \item{participants}{One row per participant. See
#'     [gorilla_participants()].}
#'   \item{files}{One row per file read, with the experiment, version, node,
#'     builder, task and number of rows.}
#' }
#'
#' @seealso [gorilla_trials()], [gorilla_wide()], [gorilla_participants()]
#'
#' @examples
#' path <- gorilla_example()
#' g <- read_gorilla(path)
#' g
#' g$files
#' @export
read_gorilla <- function(path, quiet = FALSE) {
  check_flag(quiet, "quiet")
  tmp <- tempfile("silverback")
  on.exit(unlink(tmp, recursive = TRUE), add = TRUE)
  files <- find_gorilla_files(path, tmp)
  if (length(files) == 0L) {
    stop("No Gorilla files (data_exp_*.csv or data_exp_*.xlsx) found in `path`. ",
         "ZIP archives inside a folder are not opened; name them directly.", call. = FALSE)
  }
  parsed <- lapply(files, read_gorilla_file)
  info <- parsed |> purrr::map("info") |> dplyr::bind_rows()
  meta <- parsed |> purrr::map("meta") |> bind()
  repeated <- repeated_files(meta)
  if (length(repeated)) {
    warning("The same participants and nodes are in more than one file: ", first_few(repeated),
            ". Their rows were read twice, as when a folder has both combined files and files ",
            "for single nodes, both CSV and Excel files, or a copy of a download. Read each ",
            "download only once.", call. = FALSE)
  }
  empty <- info$rows == 0L
  if (any(empty) && !quiet) {
    message("Skipped ", plural(sum(empty), "file"),
            " without data (nodes no participant reached): ",
            info$file[empty] |> paste(collapse = ", "))
  }
  tasks <- parsed |> purrr::map("task") |> bind()
  if (!is.null(tasks)) {
    tasks <- tasks |>
      add_missing(c("participant_private_id", "tree_node_key", "task_name", "utc_timestamp")) |>
      convert_types(keep = c(id_cols, label_cols, "response", "trial_number"))
  }
  questionnaires <- parsed |> purrr::map("questionnaire") |> bind()
  if (!is.null(questionnaires)) {
    questionnaires <- questionnaires |>
      dplyr::mutate(experiment_version = as_num(experiment_version),
                    quantised = as_num(quantised))
  }
  out <- list(
    tasks = tasks,
    questionnaires = questionnaires,
    participants = build_participants(meta),
    files = info
  )
  class(out) <- "gorilla_data"
  out
}

data_pattern <- "^data_exp_.*\\.(csv|xlsx)$"

find_gorilla_files <- function(path, tmp, pattern = data_pattern) {
  if (!is.character(path) || length(path) == 0L) {
    stop("`path` must be one or more paths to folders, CSV or Excel files or ZIP files.",
         call. = FALSE)
  }
  path |>
    lapply(\(p) {
      if (dir.exists(p)) {
        listed <- list.files(p, recursive = TRUE, full.names = TRUE)
        listed <- listed[!stringr::str_detect(listed, "(^|/)__MACOSX/|(^|/)\\._")]
        name <- basename(listed)
        listed[stringr::str_detect(name, stringr::regex(pattern, ignore_case = TRUE))]
      } else if (file.exists(p) &&
                 stringr::str_detect(p, stringr::regex("\\.zip$", ignore_case = TRUE))) {
        dest <- file.path(tmp, length(list.files(tmp)) + 1L)
        dir.create(dest, recursive = TRUE, showWarnings = FALSE)
        tryCatch(utils::unzip(p, exdir = dest), warning = function(w) {
          stop(basename(p), " could not be unzipped. It may be damaged or not a ZIP file.",
               call. = FALSE)
        })
        find_gorilla_files(dest, tmp, pattern)
      } else if (file.exists(p)) {
        p
      } else {
        stop("Path not found: ", p, call. = FALSE)
      }
    }) |>
    unlist() |>
    unique()
}

parse_file_name <- function(file) {
  m <- basename(file) |>
    stringr::str_match("^data_exp_([0-9]+)-v([0-9]+|all)_([a-z]+)(-([a-z0-9]+))?")
  kind <- stringr::str_remove(m[1, 4], "s$")
  list(experiment = m[1, 2], version = m[1, 3], kind = kind,
       node = if (is.na(m[1, 6])) NA_character_ else paste0(kind, "-", m[1, 6]))
}

delim_pattern <- paste0("[,;\t](?=\"?Participant Private ID)|",
                        "(?<=Participant Private ID\"?)[,;\t]")

file_format <- function(file) {
  bytes <- read_bytes(file)
  bom <- utils::head(bytes, 2L)
  if (identical(bom, as.raw(c(0xff, 0xfe))) || identical(bom, as.raw(c(0xfe, 0xff)))) {
    encoding <- if (bom[1L] == as.raw(0xff)) "UTF-16LE" else "UTF-16BE"
    text <- iconv(list(bytes[-(1:2)]), encoding, "UTF-8")
  } else {
    if (length(grepRaw(as.raw(0L), bytes, fixed = TRUE))) {
      stop(basename(file), " is not a text file.", call. = FALSE)
    }
    text <- rawToChar(bytes)
    encoding <- if (validUTF8(text)) "UTF-8" else "windows-1252"
    if (encoding != "UTF-8") {
      undefined <- grepl("[\\x81\\x8d\\x8f\\x90\\x9d]", text, perl = TRUE, useBytes = TRUE)
      text <- if (undefined) NA else iconv(text, encoding, "UTF-8")
    }
  }
  if (is.na(text)) {
    stop(basename(file), " is in an encoding that could not be recognised. Download it again, ",
         "or save it as 'CSV UTF-8'.", call. = FALSE)
  }
  first <- stringr::str_extract(text, "^[^\r\n]*")
  delim <- stringr::str_extract(first, delim_pattern)
  list(encoding = encoding, text = if (encoding != "UTF-8") text,
       delim = dplyr::coalesce(delim, ","), first = first)
}

warn_encoding <- function(files) {
  warning("Read as Windows-1252 (Latin-1), as saved by spreadsheet programs on Windows, because ",
          "not in UTF-8, the encoding 'Gorilla' uses: ", files |> basename() |> first_few(3L),
          ". Check that special characters look right.", call. = FALSE)
}

warn_rounded <- function(timestamp, file) {
  rounded <- stringr::str_detect(timestamp, "[eE]\\+")
  if (any(rounded, na.rm = TRUE)) {
    warning(files_with(rounded, file), ": a spreadsheet program rounded the timestamps when the ",
            "file was saved (as in 1.77E+12), so all times are wrong. Download the file again.",
            call. = FALSE)
  }
}

warn_unidentified <- function(lost, file) {
  if (any(lost)) {
    warning(files_with(lost, file), ": ", plural(sum(lost), "row"), " without a Participant ",
            "Private ID left out. The file may have been edited.", call. = FALSE)
  }
}

read_delim_chr <- function(files, format, ...) {
  withCallingHandlers(
    readr::read_delim(if (is.null(format$text)) files else I(format$text), delim = format$delim,
                      col_types = readr::cols(.default = readr::col_character()),
                      na = "", trim_ws = FALSE, name_repair = "minimal",
                      progress = FALSE, lazy = FALSE, ...),
    vroom_parse_issue = function(w) invokeRestart("muffleWarning")
  )
}

read_csv_chr <- function(file) {
  format <- file_format(file)
  if (format$encoding == "windows-1252") warn_encoding(file)
  df <- read_delim_chr(file, format)
  if (ncol(df) == 0L) return(df)
  eof <- which(stringr::str_trim(df[[1L]]) == "END OF FILE")
  bad <- readr::problems(df)$row |> unique() |> setdiff(eof + 1L)
  faults <- c(
    if (length(bad)) paste0(plural(length(bad), "line"), " with the wrong number of columns (line ",
                            first_few(bad), ")"),
    if (length(eof) == 0L) "no END OF FILE row"
  )
  if (length(faults)) {
    warning(basename(file), ": ", paste(faults, collapse = " and "),
            ". The file may have been edited or cut off.", call. = FALSE)
  }
  df
}

read_xlsx_chr <- function(file) {
  tryCatch(
    readxl::read_xlsx(file, sheet = 1L, col_types = "text", na = "",
                      trim_ws = FALSE, .name_repair = "minimal"),
    error = function(e) {
      stop(basename(file), " could not be read as an Excel file. It may be damaged ",
           "or saved in another format.", call. = FALSE)
    }
  )
}

read_table_chr <- function(file) {
  is_excel <- stringr::str_detect(file, stringr::regex("\\.xlsx$", ignore_case = TRUE))
  df <- if (is_excel) read_xlsx_chr(file) else read_csv_chr(file)
  df <- drop_empty_cols(df, keep = setdiff(names(df), c("", NA)))
  names(df)[names(df) %in% c("", NA)] <- "Unnamed"
  dup <- unique(names(df)[duplicated(names(df))])
  if (length(dup)) {
    names(df) <- make.unique(names(df), sep = " ")
    warning(basename(file), ": ", paste0("`", dup, "`", collapse = ", "),
            if (length(dup) > 1L) " are column names that appear" else
              " is a column name that appears",
            " more than once. Later copies get a number, as in `", dup[1L], " 1`.",
            call. = FALSE)
  }
  df
}

participant_rows <- function(raw, file) {
  if (ncol(raw) == 0L) return(tibble::tibble(`Participant Private ID` = character()))
  if (!"Participant Private ID" %in% names(raw)) {
    stop(basename(file), " does not look like a Gorilla export: it has no ",
         "`Participant Private ID` column.", call. = FALSE)
  }
  known <- !is.na(raw[["Participant Private ID"]])
  warn_unidentified(!known & !is.na(col_of(raw, "UTC Timestamp")), file)
  rows <- raw[known, ]
  copies <- nrow(rows) - dplyr::n_distinct(rows)
  if (copies) {
    warning(basename(file), ": ", copies,
            if (copies > 1L) " rows are exact copies" else " row is an exact copy",
            " of another row. The file may have been edited; remove the copies if they should ",
            "not be there.", call. = FALSE)
  }
  warn_rounded(col_of(rows, "UTC Timestamp"), file)
  rows
}

detect_builder <- function(cols, kind) {
  if (all(c("Zone Type", "Component Name") %in% cols)) return("task_mixed")
  if ("Zone Type" %in% cols) return("task_builder_1")
  if ("Component Name" %in% cols || all(c("Display", "Screen") %in% cols)) {
    return("task_builder_2")
  }
  if ("Question Key" %in% cols && "Key" %in% cols) return("questionnaire_mixed")
  if ("Question Key" %in% cols) return("questionnaire_builder_1")
  if (all(c("Key", "Response Type") %in% cols)) return("questionnaire_builder_2")
  if (identical(kind, "task")) return("task_unknown")
  if (any(stringr::str_detect(cols, " object-[0-9]+\\s"))) return("questionnaire_builder_2_wide")
  "questionnaire_builder_1_wide"
}

own_cols <- function(cols, builder_cols) {
  cols <- setdiff(cols, c(meta_cols, builder_cols))
  cols[!stringr::str_detect(cols, node_col_pattern) &
         !stringr::str_detect(cols, "^(Manipulation|Store|Spreadsheet): ")]
}

task_rows <- function(raw, builder) {
  if (builder == "task_mixed") {
    nodes <- unique(raw[["Tree Node Key"]][!is.na(raw[["Zone Type"]])])
    tb1 <- raw[["Tree Node Key"]] %in% nodes
    return(dplyr::bind_rows(task_rows(drop_empty_cols(raw[tb1, ]), "task_builder_1"),
                            task_rows(drop_empty_cols(raw[!tb1, ]), "task_builder_2")))
  }
  if (builder == "task_builder_1") {
    extra <- own_cols(names(raw), tb1_cols)
    raw <- raw |>
      dplyr::rename_with(\(n) paste0("Spreadsheet: ", n, recycle0 = TRUE), dplyr::all_of(extra))
  }
  raw <- raw |> dplyr::rename_with(clean_names)
  raw$builder <- builder
  raw
}

read_gorilla_file <- function(file) {
  raw <- file |> read_table_chr() |> participant_rows(file)
  fn <- parse_file_name(file)
  builder <- detect_builder(names(raw), fn$kind)
  kind <- if (startsWith(builder, "task")) "task" else "questionnaire"
  values <- function(col, fallback) {
    v <- col_of(raw, col) |> stats::na.omit() |> unique()
    if (length(v) == 0L) fallback else v[order(as_num(v), v)] |> paste(collapse = ", ")
  }
  info <- tibble::tibble(
    file = basename(file),
    experiment = values("Experiment ID", fn$experiment),
    version = values("Experiment Version", fn$version),
    node = values("Tree Node Key", fn$node),
    kind = kind,
    builder = builder,
    task = values("Task Name", NA_character_),
    rows = nrow(raw)
  )
  if (nrow(raw) == 0L) return(list(info = info))
  rows <- if (kind == "task") task_rows(raw, builder) else questionnaire_long(raw, builder)
  if (!is.null(rows)) rows$file <- basename(file)
  meta <- raw |>
    dplyr::select(dplyr::any_of(meta_cols), dplyr::matches(node_col_pattern, ignore.case = FALSE),
                  dplyr::starts_with("Store: ")) |>
    dplyr::rename_with(clean_names) |>
    dplyr::mutate(path = file)
  out <- list(info = info, meta = meta)
  out[[kind]] <- rows
  out
}
