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
  f <- file.path(new_dir(), "latin.csv")
  writeBin(c(charToRaw("Participant Private ID,Response\n1,Gr"), as.raw(c(0xf6, 0xdf)),
             charToRaw("e "), as.raw(0x80), charToRaw("\nEND OF FILE\n")), f)
  expect_warning(d <- read_table_chr(f), "Read as Windows-1252.*latin.csv")
  expect_equal(d$Response, c("Gr\u00f6\u00dfe \u20ac", NA))
  dir <- example_copy()
  path <- file.path(dir, tb2)
  tsv <- file.path(new_dir(), "tabs.csv")
  readr::write_tsv(read_chr(path), tsv, na = "")
  text <- rawToChar(readBin(tsv, "raw", file.size(tsv)))
  Encoding(text) <- "UTF-8"
  writeBin(c(as.raw(c(0xff, 0xfe)), iconv(text, "UTF-8", "UTF-16LE", toRaw = TRUE)[[1L]]), path)
  expect_no_warning(g <- read_gorilla(dir, quiet = TRUE))
  csv <- example_data()
  expect_equal(dplyr::select(g$tasks, -file), dplyr::select(csv$tasks, -file))
})

test_that("a second copy of a download gives a warning", {
  dir <- example_copy()
  file.copy(file.path(dir, tb2), file.path(dir, sub("\\.csv$", " (1).csv", tb2)))
  expect_warning(read_gorilla(dir, quiet = TRUE),
                 "more than one file: data_exp_123456-v3_task-ld2k \\(1\\)")
})

test_that("a column name that appears twice is kept with a number", {
  dir <- example_copy()
  d <- read_chr(file.path(dir, tb1))
  d$Clash <- ifelse(is.na(d$`Participant Private ID`), NA, "yes")
  names(d)[names(d) == "Clash"] <- "Correct"
  readr::write_csv(d, file.path(dir, tb1), na = "")
  expect_warning(g <- read_gorilla(dir, quiet = TRUE), "`Correct` is a column name that appears")
  tr <- gorilla_trials(g, task = "Rhyme judgement")
  csv <- gorilla_trials(example_data(), task = "Rhyme judgement")
  expect_equal(tr$correct, csv$correct)
  expect_true(all(tr$spreadsheet_correct_1 == "yes"))
  names(d)[names(d) == "Word 1"] <- "Response"
  readr::write_csv(d, file.path(dir, tb1), na = "")
  expect_warning(read_gorilla(dir, quiet = TRUE), "are column names that appear more than once")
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
  files <- write_gorilla(g, new_dir(), by_task = TRUE)
  expect_true("trials_unknown_task.csv" %in% basename(files))
})

test_that("writing an export without data writes nothing", {
  g <- read_gorilla(example_copy("data_exp_123456-v3_questionnaire-zz1e.csv"), quiet = TRUE)
  out <- file.path(new_dir(), "out")
  expect_message(files <- write_gorilla(g, out), "Nothing to write")
  expect_length(files, 0L)
  expect_false(dir.exists(out))
})

test_that("arguments of the wrong type give clear errors", {
  g <- example_data()
  expect_error(read_gorilla(gorilla_example(), quiet = "yes"), "`quiet` must be TRUE or FALSE")
  expect_error(gorilla_trials(g, all_rows = NA), "`all_rows` must be TRUE or FALSE")
  expect_error(gorilla_trials(g, task = 1), "`task` must be a character vector or NULL")
  expect_error(gorilla_wide(g, quantised = "no"), "`quantised` must be TRUE or FALSE")
  expect_error(gorilla_checks(g, fast = c(100, 200)), "`fast` must be a single number")
  expect_error(gorilla_checks(g, max_same = 2),
               "`max_same` must be a single number between 0 and 1")
  expect_error(gorilla_checks(g, balance = 0.5), "`balance` must be a single number of at least 1")
  expect_error(summary(g, slow = "long"), "`slow` must be a single number")
  file <- file.path(new_dir(), "file")
  file.create(file)
  expect_error(write_gorilla(g, file, by_task = NA), "`by_task` must be TRUE or FALSE")
  expect_error(write_gorilla(g, file), "`path` is a file, not a folder")
  expect_error(blind_ids(g, columns = 1), "`columns` must be a character vector or NULL")
  expect_error(gorilla_example("nope.csv"), "No example file named nope.csv")
  expect_error(read_eyetracking(gorilla_example(), zones = 1), "`zones` must be a character vector")
})

test_that("summary works on data whose tasks were filtered to no rows", {
  g <- example_data()
  g$tasks <- g$tasks[0, ]
  expect_no_warning(s <- summary(g))
  expect_null(s$tasks)
})

test_that("a damaged ZIP archive gives a plain error", {
  zip_file <- file.path(new_dir(), "broken.zip")
  writeLines("not a zip archive", zip_file)
  expect_error(read_gorilla(zip_file), "could not be unzipped. It may be damaged")
})

test_that("rows that are exact copies give a warning", {
  dir <- example_copy()
  path <- file.path(dir, tb2)
  edit_lines(path, \(l) l[c(1:3, 3:length(l))])
  expect_warning(read_gorilla(dir, quiet = TRUE), "1 row is an exact copy of another row")
  edit_lines(path, \(l) l[c(1:3, 3:length(l))])
  expect_warning(read_gorilla(dir, quiet = TRUE), "2 rows are exact copies of another row")
})

test_that("a task or questionnaire with one participant is printed in the singular", {
  dir <- example_copy()
  edit_lines(file.path(dir, tb2), \(l) l[c(1, 2, length(l))])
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
    stringr::str_replace_all("Spreadsheet A", "Spreadsheet \u00c4") |>
    iconv("UTF-8", "windows-1252", toRaw = TRUE) |>
    purrr::pluck(1L) |>
    writeBin(latin)
  expect_warning(eye <- read_eyetracking(latin), "Read as Windows-1252")
  expect_equal(unique(eye$gaze$spreadsheet), "Spreadsheet \u00c4")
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
  expect_output(print(read_eyetracking(zones)),
                "0 gaze samples from 0 participants in 0 recordings$")
})

test_that("blind_ids needs existing columns and covers the questionnaires", {
  g <- example_data()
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
  g <- example_data()
  g[c("tasks", "questionnaires", "participants")] <-
    purrr::map(g[c("tasks", "questionnaires", "participants")], \(d) d[0, ])
  expect_output(print(g), "version 3\n0 participants\n1 empty file skipped$")
})

test_that("missing reaction times, scores and responses give NA without warnings", {
  g <- example_data()
  g$tasks$reaction_time <- NA
  g$tasks$correct <- NA
  s <- summary(g)$tasks
  expect_false(any(is.nan(c(s$correct, s$fast, s$slow))))
  g$tasks <- g$tasks |> dplyr::filter(response_type %in% "continue")
  expect_no_warning(s <- summary(g)$tasks)
  expect_equal(s$responses_max, 0L)
})

test_that("a file in an unknown encoding gives an error", {
  f <- file.path(new_dir(), "data_exp_55555-v1_task-ab12.csv")
  writeBin(c(charToRaw("Participant Private ID,Response\n1,"), as.raw(c(0x81, 0xe9)),
             charToRaw("\n")), f)
  expect_error(read_gorilla(f), "is in an encoding that could not be recognised")
  expect_error(read_eyetracking(f), "is in an encoding that could not be recognised")
})

test_that("empty rows and unnamed columns added by a spreadsheet program are ignored", {
  expected <- example_data()
  dir <- example_copy()
  for (f in file.path(dir, c(tb1, tb2))) {
    edit_lines(f, \(l) {
      commas <- strrep(",", lengths(strsplit(l[1], ",")) - 1)
      paste0(append(l, c(commas, commas), length(l) - 1), ",,")
    })
  }
  expect_no_warning(g <- read_gorilla(dir, quiet = TRUE))
  expect_equal(g, expected)
})

test_that("an unnamed column with values is kept", {
  dir <- example_copy(tb1)
  edit_lines(file.path(dir, tb1), \(l) paste0(l, c(",", rep(",x", length(l) - 2), ",")))
  expect_equal(unique(read_gorilla(dir)$tasks$spreadsheet_unnamed), "x")
})

test_that("decimal commas are read and rounded timestamps give a warning", {
  expected <- example_data()
  dir <- example_copy()
  decimal_commas(file.path(dir, tb2))
  expect_warning(g <- read_gorilla(dir, quiet = TRUE), "ld2k.csv: a spreadsheet program rounded")
  columns <- c("rt", "correct", "response", "trial")
  expect_equal(gorilla_trials(g)[columns], gorilla_trials(expected)[columns])
  recording <- list.files(dir, "collection-1-", full.names = TRUE)
  gaze <- read_eyetracking(recording)$gaze
  decimal_commas(recording)
  expect_warning(eye <- read_eyetracking(recording), "a spreadsheet program rounded")
  recordings <- list.files(dir, "collection-[23]-", full.names = TRUE)
  edit_lines(recordings[2], \(l) sub("\"[0-9]{13}\"", "\"1.77251E+12\"", l))
  expect_warning(read_eyetracking(recordings), paste0("^", basename(recordings[2]), ": a spread"))
  expect_equal(dplyr::select(eye$gaze, -time), dplyr::select(gaze, -time))
})

test_that("empty rows at the end of a recording are no samples", {
  dir <- example_copy()
  recording <- list.files(dir, "collection-1-", full.names = TRUE)
  expected <- read_eyetracking(recording)
  edit_lines(recording, \(l) c(l, strrep(",", lengths(strsplit(l[1], ",")) - 1)))
  expect_equal(read_eyetracking(recording), expected)
})

test_that("a file saved as UTF-16 with the bytes in the other order is read", {
  path <- file.path(example_copy(tb2), tb2)
  expected <- read_gorilla(path)
  text <- rawToChar(read_bytes(path))
  writeBin(c(as.raw(c(0xfe, 0xff)), iconv(text, "UTF-8", "UTF-16BE", toRaw = TRUE)[[1L]]), path)
  expect_equal(read_gorilla(path), expected)
})

test_that("data with only tasks or only questionnaires are described, blinded and refused", {
  tasks <- read_gorilla(gorilla_example(tb1))
  expect_error(gorilla_wide(tasks), "The data contain no questionnaires")
  expect_null(blind_ids(tasks)$questionnaires)
  consent <- read_gorilla(gorilla_example("data_exp_123456-v3_questionnaire-cn4x.csv"))
  expect_error(gorilla_trials(consent), "The data contain no tasks")
  expect_null(blind_ids(consent)$tasks)
})

test_that("a questionnaire that nobody answered has no answers", {
  for (columns in list(c("Question Key", "Response"), "mood object-1 Response")) {
    dir <- new_dir()
    rows <- meta("101", "Survey", "questionnaire-aa11", 1)
    rows[columns] <- ""
    write_export(dir, "data_exp_55555-v1_questionnaire-aa11.csv", rows)
    g <- read_gorilla(dir)
    expect_null(g$questionnaires)
    expect_output(print(g), "1 participant")
  }
})

test_that("several versions are printed in the order of their numbers", {
  dir <- new_dir()
  rows <- rbind(responses("101", "a", version = "10"), responses("102", "a", version = "9"))
  write_export(dir, "data_exp_55555-vall_tasks.csv", rows)
  expect_output(print(read_gorilla(dir)), "versions 9, 10")
})
