test_that("the example is read and sorted", {
  expect_message(g <- read_gorilla(gorilla_example()), "without data")
  expect_s3_class(g, "gorilla_data")
  expect_setequal(unique(g$tasks$task_name), c("Lexical decision", "Rhyme judgement"))
  expect_setequal(unique(g$questionnaires$task_name), c("Consent", "Background"))
  expect_equal(nrow(g$participants), 6L)
  expect_equal(nrow(g$files), 5L)
  expect_equal(sum(g$files$rows == 0L), 1L)
  expect_false(any(g$tasks$event_index %in% "END OF FILE"))
  expect_output(print(g), "experiment 123456")
})

test_that("quiet suppresses the message about empty files", {
  expect_silent(example_data())
})

test_that("builders are detected", {
  g <- example_data()
  b <- stats::setNames(g$files$builder, g$files$file)
  expect_equal(unname(b[tb2]), "task_builder_2")
  expect_equal(unname(b[tb1]), "task_builder_1")
  expect_equal(unname(b["data_exp_123456-v3_questionnaire-cn4x.csv"]), "questionnaire_builder_1")
  expect_equal(unname(b["data_exp_123456-v3_questionnaire-bg9q.csv"]), "questionnaire_builder_2")
})

test_that("Task Builder 1 spreadsheet columns get the spreadsheet_ prefix", {
  g <- example_data()
  expect_true(all(c("spreadsheet_word_1", "spreadsheet_word_2", "spreadsheet_rhyme",
                    "spreadsheet_word", "spreadsheet_answer", "store_score") %in% names(g$tasks)))
})

test_that("single files and zip archives are read", {
  f <- gorilla_example(tb1)
  g <- read_gorilla(f)
  expect_equal(unique(g$tasks$task_name), "Rhyme judgement")
  renamed <- file.path(new_dir(), "rhymes.csv")
  file.copy(f, renamed)
  expect_equal(nrow(read_gorilla(renamed)$tasks), nrow(g$tasks))
  zip_file <- zip_files(list.files(gorilla_example(), full.names = TRUE))
  before <- list.files(tempdir())
  z <- read_gorilla(zip_file, quiet = TRUE)
  expect_equal(nrow(z$tasks), nrow(example_data()$tasks))
  expect_setequal(list.files(tempdir()), before)
  expect_error(read_gorilla(dirname(zip_file)), "ZIP archives inside a folder are not opened")
})

test_that("a byte order mark is removed from the first column name", {
  dir <- new_dir()
  wide_qb2(dir, bom = TRUE)
  g <- read_gorilla(dir)
  expect_false(any(grepl("event", g$questionnaires$item, ignore.case = TRUE)))
})

test_that("missing paths, other files and folders without exports give errors", {
  expect_error(read_gorilla("no/such/folder"), "^Path not found: no/such/folder$")
  expect_error(read_gorilla(1), "must be")
  other <- file.path(new_dir(), "other.csv")
  utils::write.csv(data.frame(a = "END OF FILE"), other, row.names = FALSE)
  expect_error(read_gorilla(other), paste0("^", basename(other), " does not look like a Gorilla export"))
  xl <- new_dir()
  file.create(file.path(xl, "data_exp_1-v1_tasks.xlsx"))
  expect_error(read_gorilla(xl), "^data_exp_1-v1_tasks.xlsx could not be read as an Excel file")
  dir <- new_dir()
  expect_error(read_gorilla(dir), "No Gorilla files")
})

test_that("numbers are converted only when no information is lost", {
  expect_identical(convert_value(c("1", "2", NA)), c(1L, 2L, NA))
  expect_identical(convert_value(c("1.5", "2")), c(1.5, 2))
  expect_identical(convert_value(c("007", "010")), c("007", "010"))
  expect_identical(convert_value(c("T", "F")), c("T", "F"))
  expect_identical(convert_value(c("1.1", "1.10")), c("1.1", "1.10"))
  expect_identical(convert_value("12345678901234567"), "12345678901234567")
  expect_identical(convert_value(c("1E2", "2E1")), c("1E2", "2E1"))
  expect_identical(convert_value(c("1e-07", "1.5E+3")), c(1e-07, 1500))
  expect_identical(convert_value(c("", NA)), c(NA, NA))
  expect_type(convert_value("1767225600000"), "double")
})

test_that("a download with only empty files is reported as such", {
  dir <- new_dir()
  file.copy(gorilla_example("data_exp_123456-v3_questionnaire-zz1e.csv"), dir)
  g <- read_gorilla(dir, quiet = TRUE)
  expect_output(print(g), "no data")
  expect_null(g$participants)
  expect_equal(nrow(gorilla_checks(g)), 0L)
})

test_that("files saved again with semicolons are read", {
  f <- gorilla_example(tb1)
  d <- read_chr(f)
  dir <- new_dir()
  readr::write_delim(d, file.path(dir, basename(f)), delim = ";", na = "")
  expect_equal(read_gorilla(dir)$tasks, read_gorilla(f)$tasks)
})

test_that("tab-separated files are read", {
  f <- gorilla_example(tb1)
  d <- read_chr(f)
  dir <- new_dir()
  readr::write_tsv(d, file.path(dir, basename(f)), na = "")
  expect_equal(read_gorilla(dir)$tasks, read_gorilla(f)$tasks)
})

test_that("tab-separated files with a question text in the header are read", {
  dir <- new_dir()
  rows <- rbind(meta("601", "Consent", "questionnaire-t1", 1),
                meta("602", "Consent", "questionnaire-t1", 1))
  option <- "Consent object-7 I agree,\nand I have read the text"
  quote <- function(v) paste0('"', v, '"')
  lines <- c(paste(quote(c(names(rows), option, paste(option, "Quantised"))), collapse = "\t"),
             paste(quote(c(unlist(rows[1, ]), "1", "1")), collapse = "\t"),
             paste(quote(c(unlist(rows[2, ]), "0", "0")), collapse = "\t"), "END OF FILE")
  writeLines(lines, file.path(dir, "data_exp_55555-v1_questionnaire-t1.csv"))
  expect_no_warning(g <- read_gorilla(dir))
  expect_equal(nrow(g$participants), 2L)
  q <- g$questionnaires
  expect_equal(unique(q$item), "Consent-I agree, and I have read the text")
  expect_equal(q$response, c("1", "0"))
  expect_equal(q$quantised, c(1, 0))
})

test_that("older exports with UTC Date and Local Date are not spreadsheet columns", {
  f <- gorilla_example(tb1)
  d <- read_chr(f)
  names(d)[names(d) == "UTC Date and Time"] <- "UTC Date"
  names(d)[names(d) == "Local Date and Time"] <- "Local Date"
  dir <- new_dir()
  readr::write_csv(d, file.path(dir, basename(f)), na = "")
  g <- read_gorilla(dir)
  expect_true(all(c("utc_date", "local_date") %in% names(g$tasks)))
  trial_cols <- names(gorilla_trials(g))
  expect_false(any(c("spreadsheet_utc_date", "spreadsheet_local_date") %in% trial_cols))
})

test_that("answers with line breaks and quotes survive", {
  dir <- new_dir()
  df <- cbind(meta("301", "Notes", "questionnaire-n1", 2), `Question Key` = c("note", "other"),
              Response = c("first line\nsecond line", "she said \"no\""))
  write_export(dir, "data_exp_55555-v1_questionnaire-n1.csv", df)
  q <- read_gorilla(dir)$questionnaires
  expect_equal(q$response, c("first line\nsecond line", "she said \"no\""))
})

test_that("mixing combined and per-node downloads gives a warning", {
  dir <- new_dir()
  file.copy(gorilla_example(tb1), dir)
  file.copy(gorilla_example(tb1),
            file.path(dir, "data_exp_123456-v3_tasks.csv"))
  expect_warning(read_gorilla(dir), "read twice")
})

test_that("combined files and files per node from different versions give no warning", {
  dir <- new_dir()
  write_export(dir, "data_exp_55555-v1_tasks.csv", meta("101", "Task", "task-ab12", 2))
  write_export(dir, "data_exp_55555-v2_task-ab12.csv", meta("102", "Task", "task-ab12", 2, "2"))
  expect_no_warning(g <- read_gorilla(dir))
  expect_equal(nrow(g$participants), 2L)
})

test_that("a combined file with both task builders gives the same responses as single files", {
  single <- example_data()
  rows <- dplyr::bind_rows(read_chr(gorilla_example(tb1)), read_chr(gorilla_example(tb2)))
  dir <- new_dir()
  readr::write_csv(rows, file.path(dir, "data_exp_123456-v3_tasks.csv"), na = "")
  g <- read_gorilla(dir)
  expect_equal(g$files$builder, "task_mixed")
  for (task in unique(single$tasks$task_name)) {
    expect_equal(gorilla_trials(g, task), gorilla_trials(single, task))
  }
  expect_setequal(setdiff(names(g$tasks), names(single$tasks)), character())
})

test_that("tasks without spreadsheet columns or with an empty Zone Type column are read", {
  dir <- new_dir()
  path <- file.path(dir, tb1)
  d <- read_chr(gorilla_example(tb1))
  readr::write_csv(d[setdiff(names(d), c("Word 1", "Word 2", "rhyme"))], path, na = "")
  expect_equal(nrow(gorilla_trials(read_gorilla(dir))), 40L)
  readr::write_csv(dplyr::mutate(d, `Component Name` = NA), path, na = "")
  expect_equal(nrow(gorilla_trials(read_gorilla(dir))), 40L)
  d <- dplyr::mutate(read_chr(gorilla_example(tb2)), `Zone Type` = NA)
  readr::write_csv(d, path, na = "")
  expect_equal(nrow(gorilla_trials(read_gorilla(dir))), 87L)
})

test_that("a bare END OF FILE line gives no warning", {
  dir <- new_dir()
  path <- file.path(dir, "data_exp_55555-v1_task-ab12.csv")
  readr::write_csv(meta("101", "Task", "task-ab12", 2), path, na = "")
  write("END OF FILE", path, append = TRUE)
  expect_no_warning(g <- read_gorilla(dir))
  expect_equal(nrow(g$tasks), 2L)
})

test_that("rows with the wrong number of columns give a warning", {
  dir <- new_dir()
  path <- file.path(dir, "data_exp_55555-v1_task-ab12.csv")
  readr::write_csv(meta("101", "Task", "task-ab12", 2), path, na = "")
  write(c("1,2", "END OF FILE"), path, append = TRUE)
  expect_warning(
    expect_warning(g <- read_gorilla(dir), "1 line with the wrong number of columns \\(line 4\\)"),
    "1 row without a Participant Private ID left out"
  )
  expect_equal(nrow(g$tasks), 2L)
})

test_that("a file that was cut off gives a warning wherever the cut is", {
  dir <- example_copy(tb2)
  path <- file.path(dir, tb2)
  text <- rawToChar(read_bytes(path))
  id <- max(gregexpr("\"9100222\"", text, fixed = TRUE)[[1L]])
  end <- regexpr("\"END OF FILE", text, fixed = TRUE)
  for (cut in c(id + 3L, id + 8L, id + 9L, end - 1L)) {
    writeBin(charToRaw(substr(text, 1L, cut)), path)
    expect_warning(read_gorilla(dir), "no END OF FILE row. The file may have been edited or cut")
  }
})

test_that("semicolons are recognised when the question texts contain commas", {
  dir <- new_dir()
  rows <- meta("601", "Consent", "questionnaire-t1aa", 1)
  rows[paste("Consent object-7 I have read, understood, and agree, freely, to part", 1:6)] <- "1"
  path <- write_export(dir, "data_exp_55555-v1_questionnaire-t1aa.csv", rows)
  expected <- read_gorilla(dir)
  readr::write_delim(read_chr(path), path, delim = ";", na = "")
  expect_no_warning(g <- read_gorilla(dir))
  expect_equal(g, expected)
})

test_that("a copy of a file in the merged short format gives a warning", {
  dir <- new_dir()
  rows <- meta("501", "", "", 1)
  rows$`questionnaire-e5f6 mood object-3 Value` <- "Fine"
  write_export(dir, "data_exp_55555-v1_questionnaires.csv", rows)
  write_export(dir, "data_exp_55555-v1_questionnaires (1).csv", rows)
  expect_warning(read_gorilla(dir), "are in more than one file")
})

test_that("only columns with the key of a node count as outcomes of nodes", {
  dir <- new_dir()
  rows <- meta("601", "Task", "task-t1aa", 1)
  rows$`Trial Number` <- "1"
  rows$`Zone Type` <- "response_button_text"
  rows[c("Order-A", "order-1", "branch-office", "randomiser-ab12", "switch-c3d4-switches")] <- "2"
  write_export(dir, "data_exp_55555-v1_task-t1aa.csv", rows)
  g <- read_gorilla(dir)
  own <- c("order_a", "order_1", "branch_office")
  expect_true(all(paste0("spreadsheet_", own) %in% names(gorilla_trials(g))))
  expect_false(any(own %in% names(g$participants)))
  expect_true(all(c("randomiser_ab12", "switch_c3d4_switches") %in% names(g$participants)))
})

test_that("names of tasks, displays and screens that are numbers stay text", {
  dir <- new_dir()
  rows <- responses("101", c("a", "b"), task = "2")
  rows$Screen <- c("1.10", "1.2")
  write_export(dir, "data_exp_55555-v1_task-ab12.csv", rows)
  g <- read_gorilla(dir)
  expect_equal(gorilla_trials(g)$screen, c("1.10", "1.2"))
  expect_equal(summary(g)$tasks$task_name, "2")
})

test_that("columns of the export called File or Builder do not replace those of the package", {
  dir <- new_dir()
  file <- "data_exp_55555-v1_task-ab12.csv"
  write_export(dir, file, cbind(responses("101", "a"), File = "sound.wav", Builder = "me"))
  g <- read_gorilla(dir)
  expect_equal(g$tasks$file, file)
  expect_equal(g$tasks$builder, "task_builder_2")
})

test_that("a file larger than 2 GB gives a plain error", {
  skip_on_cran()
  skip_on_os("windows")
  path <- file.path(new_dir(), "data_exp_55555-v1_tasks.csv")
  con <- file(path, "wb")
  seek(con, 2^31, rw = "write")
  writeBin(as.raw(10L), con)
  close(con)
  expect_error(read_gorilla(path), "data_exp_55555-v1_tasks.csv is larger than 2 GB")
})

example_as_excel <- function(numbers = FALSE, env = parent.frame()) {
  dir <- new_dir(env)
  for (f in list.files(gorilla_example(), full.names = TRUE)) {
    d <- read_chr(f)
    if (numbers) {
      d <- dplyr::mutate(d, dplyr::across(dplyr::everything(), \(v) {
        text <- !is.na(v) & !grepl("^-?(0|[1-9][0-9]*)(\\.[0-9]+)?$", v)
        if (any(text) || all(is.na(v))) v else as.numeric(v)
      }))
    }
    writexl::write_xlsx(d, file.path(dir, sub("\\.csv$", ".xlsx", basename(f))))
  }
  dir
}

without_file <- function(df) if (is.null(df)) df else dplyr::select(df, -dplyr::any_of("file"))

test_that("Excel downloads give the same tables as CSV downloads", {
  skip_if_not_installed("writexl")
  csv <- example_data()
  for (numbers in c(FALSE, TRUE)) {
    xl <- read_gorilla(example_as_excel(numbers), quiet = TRUE)
    expect_equal(without_file(xl$tasks), without_file(csv$tasks))
    expect_equal(without_file(xl$questionnaires), without_file(csv$questionnaires))
    expect_equal(xl$participants, csv$participants)
    expect_equal(sub("[.]xlsx$", ".csv", xl$files$file), csv$files$file)
    expect_equal(gorilla_wide(xl), gorilla_wide(csv))
  }
})

test_that("the same file as CSV and as Excel gives a warning", {
  skip_if_not_installed("writexl")
  dir <- example_as_excel()
  file.copy(gorilla_example(tb2), dir)
  expect_warning(read_gorilla(dir, quiet = TRUE),
                 paste0("more than one file: ", tb2, ", ", sub("csv$", "xlsx", tb2)))
})
