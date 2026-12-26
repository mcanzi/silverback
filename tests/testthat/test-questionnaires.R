mood_rows <- function(node, start, answers, keys = "value") {
  rows <- meta("501", "Mood", node, length(answers))
  rows$`UTC Timestamp` <- as.character(1767225600000 + start + seq_along(answers))
  rows$`Repeat Key` <- ""
  rows$`Response Type` <- "response"
  rows$`Object Name` <- "mood"
  rows$`Object ID` <- "object-3"
  rows$Key <- keys
  rows$Response <- answers
  rows
}

test_that("quantised values are joined to their answers", {
  g <- example_data()
  q <- g$questionnaires
  gender <- q[q$item == "Gender", ]
  expect_equal(nrow(gender), 6L)
  expect_false(any(is.na(gender$quantised)))
  expect_false(any(grepl("quantised", q$item)))
  expect_true("Languages-German" %in% q$item)
})

test_that("gorilla_wide gives one row per participant", {
  g <- example_data()
  w <- gorilla_wide(g)
  expect_equal(nrow(w), 6L)
  expect_true(all(c("age", "gender", "gender_quantised", "languages_german", "consent_data") %in%
                    names(w)))
  expect_type(w$age, "integer")
  w2 <- gorilla_wide(g, task = "Consent", quantised = FALSE)
  expect_equal(names(w2), c("participant_private_id", "consent_data", "consent_withdraw"))
  expect_error(gorilla_wide(g, task = "Nope"), "Unknown questionnaire")
})

test_that("short format questionnaires from both builders are read", {
  dir <- new_dir()
  wide_qb2(dir)
  wide_qb1(dir)
  g <- read_gorilla(dir)
  expect_equal(nrow(g$participants), 2L)
  q <- g$questionnaires
  expect_setequal(unique(q$task_name), c("Survey", "Consent"))
  expect_equal(q$quantised[q$item == "mood" & q$participant_private_id == "102"], 3)
  expect_equal(q$response[q$item == "pets-Dog" & q$participant_private_id == "101"], "1")
  expect_equal(q$quantised[q$item == "grid-Reading" & q$participant_private_id == "101"], 4)
  expect_false("END QUESTIONNAIRE" %in% q$item)
  expect_setequal(q$item[q$participant_private_id == "101" & startsWith(q$item, "age")],
                  c("age object-3", "age object-9"))
  expect_no_message(w <- gorilla_wide(g))
  expect_true(all(c("age_object_3", "age_object_9", "mood_quantised", "consent_1",
                    "consent_1_quantised") %in% names(w)))
  expect_false(any(grepl("__", names(w))))
  expect_equal(w$age_object_9[w$participant_private_id == "101"], 6L)
})

test_that("combined files mixing both questionnaire builders are read", {
  dir <- new_dir()
  combined_questionnaires(dir)
  g <- read_gorilla(dir)
  expect_equal(g$files$builder, "questionnaire_mixed")
  q <- g$questionnaires
  expect_setequal(q$item, c("agree", "Reading"))
  expect_equal(q$quantised[q$item == "agree"], c(1, 1))
  orphan <- q[q$item == "Reading" & q$participant_private_id == "202", ]
  expect_true(is.na(orphan$response))
  expect_equal(orphan$quantised, 2)
  ch <- gorilla_checks(g)
  expect_true(all(c("versions", "device") %in% ch$check))
  expect_equal(ch$participant_private_id[ch$check == "device"], "202")
})

test_that("objects sharing a default name stay separate questions", {
  dir <- new_dir()
  rows <- rbind(meta("401", "Attitudes", "questionnaire-a1", 4),
                meta("402", "Attitudes", "questionnaire-a1", 4))
  rows$`Response Type` <- "response"
  rows$`Object Name` <- "Rating Scale"
  rows$Key <- rep(c("value", "quantised"), 4)
  rows$`Object ID` <- c("object-5", "object-5", "object-9", "object-9",
                        "object-9", "object-9", "object-5", "object-5")
  rows$Response <- c("2", "2", "7", "7", "6", "6", "1", "1")
  write_export(dir, "data_exp_55555-v1_questionnaire-a1.csv", rows)
  g <- read_gorilla(dir)
  expect_setequal(unique(g$questionnaires$item),
                  c("Rating Scale object-5", "Rating Scale object-9"))
  expect_no_message(w <- gorilla_wide(g))
  w <- w[order(w$participant_private_id), ]
  expect_equal(w$rating_scale_object_5, c(2L, 1L))
  expect_equal(w$rating_scale_object_9, c(7L, 6L))
  expect_equal(w$rating_scale_object_9_quantised, c(7, 6))
})

test_that("an object answered twice still goes into a __2 column", {
  dir <- new_dir()
  rows <- mood_rows("questionnaire-r1", 0, c("Good", "1", "Bad", "3"),
                    rep(c("value", "quantised"), 2))
  write_export(dir, "data_exp_55555-v1_questionnaire-r1.csv", rows)
  expect_message(w <- gorilla_wide(read_gorilla(dir)), "more than once")
  expect_equal(w$mood, "Good")
  expect_equal(w$mood__2, "Bad")
  expect_equal(w$mood__2_quantised, 3)
})

test_that("answers to a questionnaire used twice are numbered by time, not by file name", {
  dir <- new_dir()
  write_export(dir, "data_exp_55555-v1_questionnaire-zz11.csv",
               mood_rows("questionnaire-zz11", 0, "before"))
  write_export(dir, "data_exp_55555-v1_questionnaire-aa11.csv",
               mood_rows("questionnaire-aa11", 60000, "after"))
  g <- read_gorilla(dir)
  expect_message(w <- gorilla_wide(g), "more than once")
  expect_named(w, c("participant_private_id", "mood", "mood__2"))
  expect_equal(w$mood, "before")
  expect_equal(w$mood__2, "after")
  expect_s3_class(g$questionnaires$time, "POSIXct")
})

test_that("a quantised value stays with the answer of its own repetition", {
  dir <- new_dir()
  rows <- mood_rows("questionnaire-r1", 0, c("other", "Bad", "3"), c("value", "value", "quantised"))
  rows$`Repeat Key` <- c("repeat-a1b2#1", "repeat-a1b2#2", "repeat-a1b2#2")
  write_export(dir, "data_exp_55555-v1_questionnaire-r1.csv", rows)
  q <- read_gorilla(dir)$questionnaires
  expect_equal(q$repeat_key, c("repeat-a1b2#1", "repeat-a1b2#2"))
  expect_equal(q$response, c("other", "Bad"))
  expect_equal(q$quantised, c(NA, 3))
})

test_that("merged short format keeps the questionnaires inside repeat nodes", {
  dir <- new_dir()
  rows <- meta("501", "", "", 1)
  rows$`repeat-a1b2#1 questionnaire-c3d4 mood object-3 Value` <- "Good"
  rows$`repeat-a1b2#1 questionnaire-c3d4 mood object-3 Quantised` <- "1"
  rows$`repeat-a1b2#2 questionnaire-c3d4 mood object-3 Value` <- "Bad"
  rows$`questionnaire-e5f6 mood object-3 Value` <- "Fine"
  write_export(dir, "data_exp_55555-v1_questionnaires.csv", rows)
  g <- read_gorilla(dir)
  expect_no_message(w <- gorilla_wide(g))
  expect_equal(w$repeat_a1b2_1_questionnaire_c3d4_mood, "Good")
  expect_equal(w$repeat_a1b2_1_questionnaire_c3d4_mood_quantised, 1)
  expect_equal(w$repeat_a1b2_2_questionnaire_c3d4_mood, "Bad")
  expect_equal(w$questionnaire_e5f6_mood, "Fine")
  expect_false(any(startsWith(names(g$participants), "repeat_")))
  expect_output(print(g), "no name: 3 items, 1 participant")
})

test_that("a short format file with only the row of question texts has no data", {
  dir <- new_dir()
  path <- wide_qb2(dir)
  edit_lines(path, \(l) l[c(1, 2, length(l))])
  expect_message(g <- read_gorilla(dir), "Skipped 1 file without data")
  expect_null(g$questionnaires)
})

test_that("unanswered questions in the short format keep their participant and repetition", {
  dir <- new_dir()
  rows <- rbind(meta("101", "Survey", "questionnaire-aa11", 2),
                meta("102", "Survey", "questionnaire-aa11", 1))
  rows$`Repeat Key` <- c("repeat-a1b2#1", "repeat-a1b2#2", "repeat-a1b2#1")
  rows$`mood object-1 Response` <- c("", "Good", "")
  rows$`mood object-1 Quantised` <- c("", "1", "")
  rows$`mood object-1 Other` <- ""
  write_export(dir, "data_exp_55555-v1_questionnaire-aa11.csv", rows)
  g <- read_gorilla(dir)
  expect_message(w <- gorilla_wide(g), "more than once")
  expect_equal(w$participant_private_id, c("101", "102"))
  expect_equal(w$mood, c(NA, NA))
  expect_equal(w$mood__2, c("Good", NA))
  expect_equal(w$mood__2_quantised, c(1, NA))
  expect_equal(unique(g$questionnaires$item), "mood")
  expect_equal(summary(g)$questionnaires$unanswered, 0.5)
})

test_that("questionnaires combined in the short format give the same columns as single files", {
  first <- meta("601", "First", "questionnaire-aa11", 1)
  second <- meta("601", "Second", "questionnaire-bb22", 1)
  first$`age object-3 Value` <- "20"
  second$`age object-7 Value` <- "21"
  single <- new_dir()
  write_export(single, "data_exp_55555-v1_questionnaire-aa11.csv", first)
  write_export(single, "data_exp_55555-v1_questionnaire-bb22.csv", second)
  combined <- new_dir()
  rows <- dplyr::bind_rows(first, second)
  rows[is.na(rows)] <- ""
  write_export(combined, "data_exp_55555-v1_questionnaires.csv", rows)
  w <- gorilla_wide(read_gorilla(combined))
  expect_named(w, c("participant_private_id", "first_age", "second_age"))
  expect_equal(w, gorilla_wide(read_gorilla(single)))
})

test_that("the duration of a short format questionnaire is not an answer", {
  dir <- new_dir()
  rows <- meta("601", "Consent", "questionnaire-aa11", 1)
  rows$agree <- "1"
  rows$`End Questionnaire` <- "40000"
  rows$`questionnaire-aa11 END QUESTIONNAIRE` <- "40000"
  write_export(dir, "data_exp_55555-v1_questionnaire-aa11.csv", rows)
  expect_equal(read_gorilla(dir)$questionnaires$item, "agree")
})

test_that("an item called like the quantised value of another one gets its own column", {
  dir <- new_dir()
  rows <- mood_rows("questionnaire-r1", 0, c("Good", "2", "calm"), c("value", "quantised", "value"))
  rows$`Object Name`[3] <- "mood quantised"
  rows$`Object ID`[3] <- "object-4"
  write_export(dir, "data_exp_55555-v1_questionnaire-r1.csv", rows)
  w <- gorilla_wide(read_gorilla(dir))
  expect_named(w, c("participant_private_id", "mood", "mood_quantised_1", "mood_quantised"))
  expect_equal(w$mood_quantised_1, 2)
  expect_equal(w$mood_quantised, "calm")
})
