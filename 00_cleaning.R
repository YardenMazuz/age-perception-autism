# =============================================================================
# Age perception in ASD: data cleaning
# From the de-identified raw files (raw_data/) to the two analysis files (data/):
#   data/dat_all.csv                  trial-level data
#   data/Participants_data_clean.csv  participant-level data
# This is the cleaning code of the original analysis file, unchanged except for
# file paths and the participant codes in the exclusion lines, which were
# replaced together with the IDs in the raw files.
# Run from this folder:  source("00_cleaning.R")
# =============================================================================

library(tidyverse)
library(stringr)

# Helper: translate Hebrew gender labels to English
translate_responses <- function(df) {
  df |> mutate(Response = case_match(Response,
    "זכר"  ~ "Male",
    "נקבה" ~ "Female",
    .default = Response
  ))
}

# --- Raw experimental data ---
# Note: GROUP marks the task version a participant completed (ASD version =
# age task only; TD version = age task + CFMT + AQ), not the participant's group.
# Participants' group comes from the participant table (group, below).
comb_raw_data <- read.csv("raw_data/age_task_lab_files.csv", fileEncoding = "UTF-8") |>
  translate_responses()

ASD_gorilla <- read.csv("raw_data/age_task_ASD_version.csv", fileEncoding = "UTF-8") |>
  translate_responses() |>
  mutate(GROUP = "ASD", file_name = "Gorilla")

TD_gorilla <- read.csv("raw_data/age_task_TD_version.csv", fileEncoding = "UTF-8") |>
  translate_responses() |>
  mutate(GROUP = "TD", file_name = "Gorilla")

Age_no_cfmt <- read.csv("raw_data/age_task_TD_version_noCFMT.csv", fileEncoding = "UTF-8") |>
  translate_responses() |>
  group_by(Participant.Private.ID) |>
  mutate(GROUP = "TD", file_name = "Gorilla no cfmt")

# --- Demographic data ---
Demographic_comb <- read.csv("raw_data/demographics_lab_files.csv", fileEncoding = "UTF-8") |>
  mutate(across(c(Object.Name, Response), as.character)) |>
  filter(Response.Type == "response") |>
  filter(!(Object.Name == "Dropdown" & str_detect(Response, "^\\d+$"))) |>
  mutate(Object.Name = str_trim(Object.Name)) |>
  mutate(Object.Name = case_when(
    Object.Name == "Participant_number"     ~ "subid",
    Response %in% c("Female", "Male")       ~ "gender",
    str_detect(Object.Name, "^\\d+$")       ~ "age",
    Object.Name == "age"                    ~ "age",
    TRUE                                    ~ Object.Name
  )) |>
  rename(Tag = Object.Name) |>
  select(-Response.Type)

# --- CFMT (Cambridge Face Memory Test) ---
CFMT_data <- read.csv("raw_data/CFMT_trials.csv")

# --- AQ (Autism Quotient) ---
AQ_data_1 <- read.csv("raw_data/AQ_items.csv", fileEncoding = "UTF-8") |>
  select(Participant.Private.ID, Question.Key, Response) |>
  filter(Question.Key != "END QUESTIONNAIRE") |>
  filter(str_detect(Question.Key, "quantised"))

AQ_no_cfmt <- read.csv("raw_data/AQ_items_noCFMT.csv", fileEncoding = "UTF-8") |>
  select(Participant.Private.ID, Question.Key, Response) |>
  filter(Question.Key != "END QUESTIONNAIRE") |>
  filter(str_detect(Question.Key, "quantised"))

AQ_data <- rbind(AQ_data_1, AQ_no_cfmt)

# --- Lab records (manual group assignments, AQ / CFMT scores collected in the lab) ---
Gsheets <- read.csv("raw_data/lab_records.csv") |>
  mutate(subid = as.character(subid))


# ── Helper functions ──────────────────────────────────────────────────────────

# Extract trial-level age-perception measures from raw Gorilla output.
process_age_recog_data <- function(data) {
  data |>
    filter(Spreadsheet..display == "A" & Response.Type == "response") |>
    select(Participant.Private.ID, Reaction.Time, Response,
           Spreadsheet..Image, GROUP, file_name) |>
    mutate(
      Image.Name    = gsub(".jpg", "", Spreadsheet..Image),
      image.gender  = str_extract(Image.Name, "^[mf]"),
      real.age      = as.numeric(str_extract(Image.Name, "\\d+")),
      Response      = as.numeric(Response),
      Reaction.Time = as.numeric(Reaction.Time),
      abs.error     = abs(Response - real.age),
      bias          = Response - real.age
    )
}

# MAE-U: absolute deviation of each response from its image's group mean;
# z-scores RT and removes RT outliers (|z| > 2.5).
clean_and_calc_ajnd <- function(data) {
  data |>
    group_by(Image.Name, GROUP) |>
    mutate(mean_age = mean(Response, na.rm = TRUE)) |>
    ungroup() |>
    mutate(AJND = abs(mean_age - Response)) |>
    group_by(Participant.Private.ID) |>
    mutate(
      zrt           = as.numeric(scale(Reaction.Time)),
      Reaction.Time = ifelse(abs(zrt) > 2.5, NA, Reaction.Time)
    ) |>
    ungroup()
}

add_age_groups <- function(data) {
  data |>
    clean_and_calc_ajnd() |>
    mutate(
      Image.Age.Group = cut(real.age,
        breaks = c(17, 39, 59, Inf),
        labels = c("y", "m", "o")
      ),
      Image.decade = cut(real.age,
        breaks = c(18, 30, 40, 50, 60, 70, 80, 90),
        labels = c("age_18_29", "age_30_39", "age_40_49",
                   "age_50_59", "age_60_69", "age_70_79", "age_80_89"),
        right = FALSE
      )
    )
}

calc_measures_sum <- function(data, group_cols) {
  data |>
    group_by(across(all_of(c("Participant.Private.ID", "file_name", "subid", group_cols)))) |>
    summarise(
      across(
        c(bias, abs.error, Reaction.Time, AJND),
        \(x) mean(x, na.rm = TRUE),
        .names = "mean_{.col}"
      ),
      .groups = "drop"
    )
}

# Extract demographics from wide-format Gorilla output.
Participants_demo <- function(data) {
  data |>
    select(Participant.Private.ID, Response, Spreadsheet..display, Tag, file_name) |>
    filter(Spreadsheet..display == "SubID") |>
    filter(!Tag == "") |>
    pivot_wider(names_from = Tag, values_from = Response, values_fn = first) |>
    select(-Spreadsheet..display)
}

# Convert raw CFMT score to z-score using age-stratified Bowles norms.
calc_bowles_z <- function(score, age) {
  case_when(
    age < 36                    ~ (score - 55.4) / 8.5,
    age >= 36 & age < 50       ~ (score - 55.6) / 9.3,
    age >= 50 & age < 60       ~ (score - 50.7) / 9.0,
    age >= 60 & age < 70       ~ (score - 50.5) / 8.7,
    age >= 70                  ~ (score - 44.4) / 7.0,
    TRUE                       ~ NA_real_
  )
}

# Reconcile duplicate subid columns (from two join sources), merge with
# the lab records, and harmonise group labels and age/gender.
prepare_final_participants <- function(data, gsheets_data) {
  data |>
    mutate(subid = case_when(
      !is.na(subid.x) & !is.na(subid.y) & subid.x == subid.y ~ subid.x,
      is.na(subid.x)  & !is.na(subid.y)                       ~ subid.y,
      !is.na(subid.x) & is.na(subid.y)                        ~ subid.x,
      !is.na(subid.x) & !is.na(subid.y) & subid.x != subid.y ~ subid.y,
      TRUE                                                      ~ NA_character_
    )) |>
    left_join(gsheets_data, by = "subid") |>
    mutate(
      group = case_when(
        is.na(group)                          ~ GROUP,
        group %in% c("DT", "control", "td")  ~ "TD",
        group == "asd"                        ~ "ASD",
        TRUE                                  ~ group
      ),
      age    = as.numeric(age),
      Age    = as.numeric(Age),
      age    = ifelse(is.na(age), Age, age),
      gender = ifelse(is.na(gender), Gender, gender)
    ) |>
    select(-c(subid.x, subid.y, Age, Gender))
}


# ── Data cleaning & preparation ───────────────────────────────────────────────
raw_experimental_data <- bind_rows(comb_raw_data, ASD_gorilla, TD_gorilla, Age_no_cfmt)

# Process all trials; remove two known problematic participants
dat_all <- process_age_recog_data(raw_experimental_data) |>
  filter(!Participant.Private.ID %in% c("X05", "X01")) |>
  mutate(subid = str_extract(file_name, "\\d+"))

dat <- add_age_groups(dat_all)

# Participant-level summaries
measures_sum <- calc_measures_sum(dat, group_cols = c("image.gender", "Image.Age.Group")) |>
  pivot_wider(
    names_from  = c(image.gender, Image.Age.Group),
    values_from = c(mean_bias, mean_abs.error, mean_Reaction.Time, mean_AJND),
    names_sep   = "_"
  )

Participants_raw <- bind_rows(
  Participants_demo(comb_raw_data),
  Participants_demo(ASD_gorilla),
  Participants_demo(TD_gorilla),
  Participants_demo(Age_no_cfmt)
)

Participants_split <- Demographic_comb |>
  filter(!Tag %in% c("", "BEGIN", "END", "screen")) |>
  group_by(Participant.Private.ID, Tag, file_name) |>
  summarize(Response = paste(unique(Response), collapse = "; "), .groups = "drop") |>
  pivot_wider(names_from = Tag, values_from = Response) |>
  rename(age = any_of("Age"))

Participants_all_info <- bind_rows(Participants_raw, Participants_split)

Participants_data <- measures_sum |>
  left_join(Participants_all_info, by = "Participant.Private.ID") |>
  prepare_final_participants(Gsheets)

# ── CFMT scoring ──────────────────────────────────────────────────────────────
dat_CFMT <- CFMT_data |>
  mutate(subid = as.numeric(subid)) |>
  group_by(subid, condition1) |>
  summarise(CFMT_res = sum(correct), .groups = "drop") |>
  group_by(subid) |>
  mutate(CFMT_total = sum(CFMT_res)) |>
  spread(condition1, CFMT_res) |>
  ungroup() |>
  mutate(CFMT3 = learn + no_noise + noise)

Participants_data_CFMT <- left_join(
  Participants_data |> mutate(subid = as.numeric(subid)),
  dat_CFMT,
  by = "subid"
) |>
  mutate(
    zscore_bowles = calc_bowles_z(CFMT3, age),
    zscore_bobak  = case_when(
      is.na(CFMT_total)    ~ NA_real_,
      gender == "Female"   ~ (CFMT_total - 72.19) / 11.31,
      gender == "Male"     ~ (CFMT_total - 68.71) / 13.36,
      TRUE                 ~ NA_real_
    )
  ) |>
  mutate(
    zscore_bowles = coalesce(zscore_bowles, CFemaleMalet.bowles),
    zscore_bobak  = coalesce(zscore_bobak,  bobak)
  ) |>
  mutate(
    CFMT_total = case_when(
      !is.na(CFMT_total)                           ~ CFMT_total,
      !is.na(zscore_bobak) & gender == "Female"   ~ (zscore_bobak * 11.31) + 72.19,
      !is.na(zscore_bobak) & gender == "Male"     ~ (zscore_bobak * 13.36) + 68.71,
      TRUE                                          ~ CFMT_total
    ),
    CFMT3 = case_when(
      !is.na(CFMT3)                                         ~ CFMT3,
      !is.na(zscore_bowles) & age < 36                     ~ (zscore_bowles * 8.5)  + 55.4,
      !is.na(zscore_bowles) & age >= 36 & age < 50         ~ (zscore_bowles * 9.3)  + 55.6,
      !is.na(zscore_bowles) & age >= 50 & age < 60         ~ (zscore_bowles * 9.0)  + 50.7,
      !is.na(zscore_bowles) & age >= 60 & age < 70         ~ (zscore_bowles * 8.7)  + 50.5,
      !is.na(zscore_bowles) & age >= 70                    ~ (zscore_bowles * 7.0)  + 44.4,
      TRUE                                                  ~ CFMT3
    )
  )

# ── AQ scoring ────────────────────────────────────────────────────────────────
# Type A items: agreement (3–4) scores 1; Type B items: disagreement (1–2) scores 1.
type_a_pattern <- c(2, 4, 5, 6, 7, 9, 12, 13, 16, 18:23, 26, 33, 35, 39, 41:43, 45, 46)

AQ_processed <- AQ_data |>
  group_by(Participant.Private.ID) |>
  mutate(
    Response = as.numeric(Response),
    Item     = row_number(),
    Qtype    = if_else(Item %in% type_a_pattern, "A", "B"),
    Score    = case_when(
      Qtype == "A" & Response %in% c(3, 4) ~ 1,
      Qtype == "B" & Response %in% c(1, 2) ~ 1,
      TRUE                                  ~ 0
    )
  ) |>
  ungroup()

AQ_scores <- AQ_processed |>
  group_by(Participant.Private.ID) |>
  summarise(AQ.Score = sum(Score), .groups = "drop")

Participants_data_CFMT_AQ <- left_join(Participants_data_CFMT, AQ_scores,
                                        by = "Participant.Private.ID") |>
  mutate(AQ.Score = coalesce(AQ.Score, Aq))

# ── Final participant dataset ─────────────────────────────────────────────────
# Drop auxiliary columns, correct one misclassified participant (code 1065),
# and exclude participants with data-quality issues.
Participants_data_clean <- Participants_data_CFMT_AQ |>
  select(-any_of(c("file_name.x", "file_name.y", "learn", "long_form", "no_noise", "noise",
                   "Subscore1", "Subscore2", "Subscore3", "Aq",
                   "CFemaleMalet.bowles", "bobak", "GROUP"))) |>
  mutate(group = if_else(subid == "1065", "ASD", group)) |>
  filter(!subid %in% c("1007", "847", "1075", "1001"),
         !is.na(group))

# ── Save the analysis files ───────────────────────────────────────────────────
dir.create("data", showWarnings = FALSE)
write.csv(dat_all,                 "data/dat_all.csv",                 row.names = FALSE)
write.csv(Participants_data_clean, "data/Participants_data_clean.csv", row.names = FALSE)
