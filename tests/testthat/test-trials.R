test_that("trials have the same columns for both task builders", {
  g <- example_data()
  expect_no_message(gorilla_trials(g))
  ld <- gorilla_trials(g, task = "Lexical decision")
  rh <- gorilla_trials(g, task = "Rhyme judgement")
  core <- c("participant_private_id", "task_name", "trial", "screen", "response", "rt", "correct",
            "time")
  expect_true(all(core %in% names(ld)))
  expect_true(all(core %in% names(rh)))
  expect_equal(nrow(ld), 5L * 16L + 7L)
  expect_equal(nrow(rh), 5L * 8L)
  expect_type(ld$rt, "double")
  expect_type(ld$correct, "logical")
  expect_true(all(is.na(rh$display)))
  expect_true(all(startsWith(rh$component, "response_")))
  expect_true("spreadsheet_word" %in% names(ld))
  expect_false("spreadsheet_rhyme" %in% names(ld))
})

test_that("all_rows keeps the non-response rows but drops markers", {
  g <- example_data()
  all <- gorilla_trials(g, task = "Rhyme judgement", all_rows = TRUE)
  expect_equal(nrow(all), 5L * 16L)
  expect_true("fixation" %in% all$response_type)
})

test_that("unknown tasks give an error", {
  g <- example_data()
  expect_error(gorilla_trials(g, task = "Stroop"), "Unknown task")
  expect_error(gorilla_trials(list()), "read_gorilla")
})

test_that("trials keep the repeat key, task version and timing columns", {
  dir <- new_dir()
  df <- cbind(meta("201", "Timing", "task-tm01", 2), `Repeat Key` = c("r1", "r2"),
              `Task Version` = "4", Display = "Trial", Screen = "Target",
              `Component Name` = "Keyboard Response", `Object Name` = "Keys",
              `Response Type` = "response", `Trial Number` = c("1", "2"), Response = c("f", "j"),
              `Reaction Time` = c("500", "600"), `Onset Time` = c("100", "110"),
              `Absolute Onset Time` = "", `Response Duration` = c("50", ""))
  write_export(dir, "data_exp_55555-v1_task-tm01.csv", df)
  t <- gorilla_trials(read_gorilla(dir, quiet = TRUE))
  expect_equal(t$repeat_key, c("r1", "r2"))
  expect_equal(as.numeric(t$task_version), c(4, 4))
  expect_equal(t$onset_time, c(100, 110))
  expect_equal(t$response_duration, c(50, NA))
  expect_false("absolute_onset_time" %in% names(t))
  expect_true(match("onset_time", names(t)) > match("time", names(t)))
})

test_that("components without response values give a message and count objects in checks", {
  dir <- new_dir()
  click <- function(id, objects) {
    d <- responses(id, rep("", length(objects)), "Melody test", "task-mt1")
    d$`Component Name` <- "Click Response"
    d$`Object Name` <- objects
    d$`Reaction Time` <- "900"
    d
  }
  task <- rbind(click("801", rep("SAME", 12)), click("802", rep(c("SAME", "DIFFERENT"), 6)))
  write_export(dir, "data_exp_55555-v1_task-mt1.csv", task)
  g <- read_gorilla(dir)
  expect_message(tr <- gorilla_trials(g),
                 "Melody test: Click Response. These components recorded no response values")
  expect_true(all(is.na(tr$response)))
  expect_equal(tr$object[1:2], c("SAME", "SAME"))
  expect_no_message(gorilla_trials(g, quiet = TRUE))
  expect_no_message(gorilla_trials(g, all_rows = TRUE))
  expect_no_message(ch <- gorilla_checks(g))
  same <- ch[ch$check == "same_response", ]
  expect_equal(same$participant_private_id, "801")
  expect_match(same$detail, "response 'SAME' in 12 of 12")
  expect_no_message(summary(g))
  expect_no_message(write_gorilla(g, file.path(dir, "out")))
})

test_that("spreadsheet and store columns can have the names of other columns and arguments", {
  names <- c("Name", "builder", "file", "task", "fast", "start", "n", "path", "status")
  dir <- example_copy(c(tb1, tb2))
  expected <- read_gorilla(dir)
  for (f in c(tb1, tb2)) {
    d <- read_chr(file.path(dir, f))
    d[if (f == tb1) names else paste0("Spreadsheet: ", names)] <- "x"
    d[paste0("Store: ", names)] <- "y"
    readr::write_csv(d, file.path(dir, f), na = "")
  }
  g <- read_gorilla(dir)
  for (task in c("Lexical decision", "Rhyme judgement")) {
    before <- gorilla_trials(expected, task)
    after <- gorilla_trials(g, task)
    expect_equal(after[names(before)], before)
    expect_true(all(paste0("store_", tolower(names)) %in% names(after)))
    expect_true(all(paste0("spreadsheet_", names[-1]) %in% names(after)))
  }
  expect_equal(unique(gorilla_trials(g, "Lexical decision")$spreadsheet_name), "x")
  expect_equal(unique(gorilla_trials(g, "Rhyme judgement")$spreadsheet_name_1), "x")
  expect_equal(summary(g)$tasks, summary(expected)$tasks)
  expect_equal(gorilla_checks(g), gorilla_checks(expected))
})

test_that("the spreadsheet is found when old and new exports are read together", {
  dir <- new_dir()
  old <- cbind(responses("101", "a", "Old", "task-aa11"), Spreadsheet = "List 1")
  new <- cbind(responses("102", "a", "New", "task-bb22", "2"), `Current Spreadsheet` = "List 2")
  write_export(dir, "data_exp_55555-v1_task-aa11.csv", old)
  write_export(dir, "data_exp_55555-v2_task-bb22.csv", new)
  expect_equal(gorilla_trials(read_gorilla(dir))$spreadsheet, c("List 1", "List 2"))
})
