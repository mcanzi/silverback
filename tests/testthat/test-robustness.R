test_that("an empty 0-byte file is skipped like a file without data", {
  dir <- example_copy()
  file.create(file.path(dir, tb2))
  expect_message(g <- read_gorilla(dir), "Skipped 2 files without data")
  expect_equal(g$files$rows[g$files$file == tb2], 0L)
  expect_false("Lexical decision" %in% g$tasks$task_name)
})

test_that("a binary file gives a plain error", {
  dir <- example_copy()
  writeBin(as.raw(c(0x50, 0x4b, 0x03, 0x04, 0x00, 0x00, 0xff)), file.path(dir, tb2))
  expect_error(read_gorilla(dir), paste0("^", tb2, " is not a text file\\.$"))
})

test_that("files saved as Windows-1252 or UTF-16 are read with a warning or silently", {
  f <- tempfile(fileext = ".csv")
  writeBin(c(charToRaw("Participant Private ID,Response\n1,Gr"), as.raw(c(0xf6, 0xdf)),
             charToRaw("e "), as.raw(0x80), charToRaw("\n")), f)
  expect_warning(d <- read_table_chr(f), "read as Windows-1252")
  expect_equal(d$Response, "Größe €")
  dir <- example_copy()
  path <- file.path(dir, tb2)
  tsv <- tempfile()
  readr::write_tsv(read_chr(path), tsv, na = "")
  text <- rawToChar(readBin(tsv, "raw", file.size(tsv)))
  Encoding(text) <- "UTF-8"
  writeBin(c(as.raw(c(0xff, 0xfe)), iconv(text, "UTF-8", "UTF-16LE", toRaw = TRUE)[[1L]]), path)
  expect_no_warning(g <- read_gorilla(dir, quiet = TRUE))
  csv <- read_gorilla(gorilla_example(), quiet = TRUE)
  expect_equal(dplyr::select(g$tasks, -file), dplyr::select(csv$tasks, -file))
})

test_that("a second copy of a download gives a warning", {
  dir <- example_copy()
  file.copy(file.path(dir, tb2), file.path(dir, sub("\\.csv$", " (1).csv", tb2)))
  expect_warning(read_gorilla(dir, quiet = TRUE),
                 "same events appear in more than one file: data_exp_123456-v3_task-ld2k \\(1\\)")
  expect_no_warning(read_gorilla(gorilla_example(), quiet = TRUE))
})

test_that("a column name that appears twice is kept with a number", {
  dir <- example_copy()
  d <- read_chr(file.path(dir, tb1))
  d$Clash <- ifelse(is.na(d$`Participant Private ID`), NA, "yes")
  names(d)[names(d) == "Clash"] <- "Correct"
  readr::write_csv(d, file.path(dir, tb1), na = "")
  expect_warning(g <- read_gorilla(dir, quiet = TRUE), "`Correct` is a column name that appears")
  tr <- gorilla_trials(g, task = "Rhyme judgement")
  csv <- gorilla_trials(read_gorilla(gorilla_example(), quiet = TRUE), task = "Rhyme judgement")
  expect_equal(tr$correct, csv$correct)
  expect_true(all(tr$spreadsheet_correct_1 == "yes"))
})

test_that("exports without status, task name or timestamp columns still work", {
  dir <- example_copy()
  for (f in list.files(dir, full.names = TRUE)) {
    d <- read_chr(f)
    keep <- setdiff(names(d), c("Participant Status", "Task Name", "UTC Timestamp"))
    readr::write_csv(d[keep], f, na = "")
  }
  g <- read_gorilla(dir, quiet = TRUE)
  expect_output(print(g), "6 participants")
  expect_no_error(summary(g))
  expect_equal(sum(gorilla_checks(g)$check == "status"), 0L)
  files <- write_gorilla(g, tempfile(), by_task = TRUE)
  expect_true("trials_unknown_task.csv" %in% basename(files))
})

test_that("writing an export without data writes nothing", {
  g <- read_gorilla(example_copy("data_exp_123456-v3_questionnaire-zz1e.csv"), quiet = TRUE)
  out <- tempfile()
  expect_message(files <- write_gorilla(g, out), "Nothing to write")
  expect_length(files, 0L)
  expect_false(dir.exists(out))
})

test_that("arguments of the wrong type give clear errors", {
  g <- read_gorilla(gorilla_example(), quiet = TRUE)
  expect_error(read_gorilla(gorilla_example(), quiet = "yes"), "`quiet` must be TRUE or FALSE")
  expect_error(gorilla_trials(g, all_rows = NA), "`all_rows` must be TRUE or FALSE")
  expect_error(gorilla_trials(g, task = 1), "`task` must be a character vector or NULL")
  expect_error(gorilla_wide(g, quantised = "no"), "`quantised` must be TRUE or FALSE")
  expect_error(gorilla_checks(g, fast = c(100, 200)), "`fast` must be a single number")
  expect_error(gorilla_checks(g, max_same = 2),
               "`max_same` must be a single number between 0 and 1")
  expect_error(gorilla_checks(g, balance = 0.5), "`balance` must be a single number of at least 1")
  expect_error(summary(g, slow = "long"), "`slow` must be a single number")
  expect_error(write_gorilla(g, tempfile(), by_task = NA), "`by_task` must be TRUE or FALSE")
  file <- tempfile()
  file.create(file)
  expect_error(write_gorilla(g, file), "`path` is a file, not a folder")
  expect_error(blind_ids(g, columns = 1), "`columns` must be a character vector or NULL")
  expect_error(gorilla_example("nope.csv"), "No example file named nope.csv")
  expect_error(read_eyetracking(gorilla_example(), zones = 1), "`zones` must be a character vector")
})

test_that("summary works on data whose tasks were filtered to no rows", {
  g <- read_gorilla(gorilla_example(), quiet = TRUE)
  g$tasks <- g$tasks[0, ]
  expect_no_warning(s <- summary(g))
  expect_null(s$tasks)
})

test_that("a damaged ZIP archive gives a plain error", {
  zip_file <- tempfile(fileext = ".zip")
  writeLines("not a zip archive", zip_file)
  expect_error(read_gorilla(zip_file), "could not be unzipped. It may be damaged")
})

test_that("rows that are exact copies give a warning", {
  dir <- example_copy()
  path <- file.path(dir, tb2)
  lines <- readLines(path)
  writeLines(c(lines[1:3], lines[3], lines[-(1:3)]), path)
  expect_warning(g <- read_gorilla(dir, quiet = TRUE), "1 row is an exact copy of another row")
  expect_no_warning(read_gorilla(gorilla_example(), quiet = TRUE))
})

test_that("a task or questionnaire with one participant is printed in the singular", {
  dir <- example_copy()
  path <- file.path(dir, tb2)
  lines <- readLines(path)
  writeLines(c(lines[1:2], lines[length(lines)]), path)
  g <- read_gorilla(dir, quiet = TRUE)
  expect_output(print(g), "Lexical decision \\(Task Builder 2\\): 1 participant\n")
})

test_that("recordings saved as Windows-1252 or UTF-16 are read", {
  original <- list.files(gorilla_example(), "collection-1-", full.names = TRUE)
  expected <- read_eyetracking(original)$gaze |> dplyr::select(-file)
  dir <- new_dir()
  text <- rawToChar(readBin(original, "raw", file.size(original)))
  Encoding(text) <- "UTF-8"
  latin <- file.path(dir, basename(original))
  text |>
    stringr::str_replace_all("Spreadsheet A", "Spreadsheet Ä") |>
    iconv("UTF-8", "windows-1252", toRaw = TRUE) |>
    purrr::pluck(1L) |>
    writeBin(latin)
  expect_warning(eye <- read_eyetracking(latin), "1 recording is not UTF-8")
  expect_equal(unique(eye$gaze$spreadsheet), "Spreadsheet Ä")
  expect_equal(eye$files$rows, 17L)
  expect_equal(dplyr::select(eye$gaze, -file, -spreadsheet),
               dplyr::select(expected, -spreadsheet))
  utf16 <- file.path(dir, "utf16-collection-1-1.csv")
  writeBin(c(as.raw(c(0xff, 0xfe)), iconv(text, "UTF-8", "UTF-16LE", toRaw = TRUE)[[1L]]), utf16)
  expect_no_message(expect_no_warning(eye <- read_eyetracking(utf16)))
  expect_equal(eye$files$rows, 17L)
  expect_equal(unique(eye$gaze$file), basename(utf16))
  expect_equal(dplyr::select(eye$gaze, -file), expected)
})

test_that("copied recordings are read once with a warning", {
  dir <- example_copy()
  copy <- file.path(dir, "copy")
  dir.create(copy)
  recordings <- list.files(dir, "-(collection|mousetracking)-", full.names = TRUE)
  file.copy(recordings, copy)
  original <- read_eyetracking(gorilla_example())
  expect_warning(eye <- read_eyetracking(dir), "3 recordings found more than once")
  expect_equal(eye, original)
  expect_warning(mouse <- read_mousetracking(dir), "1 recording found more than once")
  expect_equal(mouse, read_mousetracking(gorilla_example()))
  renamed <- example_copy()
  file.copy(file.path(renamed, basename(recordings[1])),
            file.path(renamed, paste("Copy of", basename(recordings[1]))))
  expect_warning(eye <- read_eyetracking(renamed), "1 recording found more than once")
  expect_equal(nrow(eye$gaze), nrow(original$gaze))
  empty <- new_dir()
  file.create(file.path(empty, paste0(c("a", "b"), "-collection-1-1.csv")))
  expect_no_warning(expect_error(read_eyetracking(empty, quiet = TRUE), "No collection or"))
})

test_that("a download copied into another folder gives the right warning", {
  dir <- example_copy()
  dir.create(file.path(dir, "copy"))
  file.copy(file.path(dir, tb2), file.path(dir, "copy"))
  expect_warning(read_gorilla(dir, quiet = TRUE), paste("more than one file:", tb2))
})

test_that("zones that do not exist give a warning", {
  expect_warning(eye <- read_eyetracking(gorilla_example(), zones = "Pictures"),
                 "No zone in the recordings is named Pictures")
  expect_true(all(is.na(eye$gaze$zone_id)))
})

test_that("recordings without samples are printed without a percentage", {
  path <- list.files(gorilla_example(), "collection-1-", full.names = TRUE)
  d <- read_chr(path)
  zones <- file.path(new_dir(), basename(path))
  readr::write_csv(d[d$Type == "zone", ], zones, na = "")
  expect_output(print(read_eyetracking(zones)), "0 gaze samples from 0 participants in 0 recordings$")
})

test_that("blind_ids needs existing columns and covers the questionnaires", {
  g <- read_gorilla(gorilla_example(), quiet = TRUE)
  expect_error(blind_ids(g, "participant_publicid"), "Unknown column: participant_publicid")
  b <- blind_ids(g, c("participant_private_id", "participant_public_id"))
  expect_equal(b$participants$participant_private_id, sprintf("P%03d", 1:6))
  expect_equal(b$participants$participant_public_id, sprintf("P%03d", 1:6))
  expect_setequal(b$questionnaires$participant_private_id, sprintf("P%03d", 1:6))
  expect_setequal(b$tasks$participant_private_id, sprintf("P%03d", 1:6))
  expect_equal(gorilla_wide(b)[-1], gorilla_wide(g)[-1])
})

test_that("an export without data is described and has no participants", {
  g <- read_gorilla(gorilla_example("data_exp_123456-v3_questionnaire-zz1e.csv"), quiet = TRUE)
  expect_output(print(g), "no data \\(1 empty file\\)")
  expect_error(gorilla_participants(g, status = "complete"), "The data contain no participants")
  expect_error(write_gorilla(g, ""), "`path` must be a single folder name")
})

test_that("tables filtered to no rows are left out of the printout", {
  g <- read_gorilla(gorilla_example(), quiet = TRUE)
  g[c("tasks", "questionnaires", "participants")] <-
    purrr::map(g[c("tasks", "questionnaires", "participants")], \(d) d[0, ])
  expect_output(print(g), "version 3\n0 participants\n1 empty file skipped$")
})

test_that("missing reaction times, scores and responses give NA without warnings", {
  g <- read_gorilla(gorilla_example(), quiet = TRUE)
  g$tasks$reaction_time <- NA
  g$tasks$correct <- NA
  s <- summary(g)$tasks
  expect_false(any(is.nan(c(s$correct, s$fast, s$slow))))
  g$tasks <- g$tasks |> dplyr::filter(response_type %in% "continue")
  expect_no_warning(s <- summary(g)$tasks)
  expect_equal(s$responses_max, 0L)
})
