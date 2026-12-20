# Precision and bias in facial age estimation in autism: data and analysis code

Hartston, M., Mazuz, Y., Hadad, B. S., & Ganel, T.
University of Haifa & Ben-Gurion University of the Negev

This repository holds the de-identified data and the R code for the study *Precision and bias in facial age estimation in autism*. <!-- add the citation / DOI when published -->

## Study overview

Autistic (ASD) and non-autistic (TD) adults estimated the age, in years, of 144 neutral-expression faces covering the adult lifespan, ages 18–89, with one female and one male face for each year. Each face was shown once, in random order, with up to 7 s to respond. Participants also completed the Autism-Spectrum Quotient (AQ) and the Cambridge Face Memory Test (CFMT).

Measures:
- **bias**: estimated age minus chronological age;
- **MAE** (`abs.error`): absolute error around the chronological age;
- **MAE-U** (`AJND`): absolute error around the face's mean perceived age (Ganel et al., 2026).

Ethics: approved by the University of Haifa IRB (#046/20). All participants gave informed consent.

## Contents

```
├── README.md
├── 00_cleaning.R                     raw_data/  ->  data/
├── age_perception_ASD.Rmd            all analyses and figures (reads data/)
├── raw_data/                         de-identified raw data
│   ├── age_task_lab_files.csv          age-estimation task, sessions collected in the lab
│   ├── age_task_ASD_version.csv        age-estimation task, online, ASD task version
│   ├── age_task_TD_version.csv         age-estimation task, online, TD task version
│   ├── age_task_TD_version_noCFMT.csv  age-estimation task, online, TD version, later participants
│   ├── demographics_lab_files.csv      demographic questionnaire (lab sessions)
│   ├── CFMT_trials.csv                 CFMT, one row per trial
│   ├── AQ_items.csv                    AQ, one row per item response
│   ├── AQ_items_noCFMT.csv             AQ, later participants
│   └── lab_records.csv                 lab records: group, AQ and CFMT scores collected earlier, age, gender
└── data/                             cleaned data produced by 00_cleaning.R
    ├── dat_all.csv                     trial level
    ├── Participants_data_clean.csv     participant level
    └── codebook.csv
```

## How to reproduce

1. Install R and the packages loaded in `00_cleaning.R` and in the `setup` chunk of `age_perception_ASD.Rmd`.
2. With this folder as the working directory, run `source("00_cleaning.R")`. It rebuilds the two files in `data/`.
3. Knit `age_perception_ASD.Rmd`. Figures are saved as PNG files in the same folder.

## Important notes on the data

- **Task version is not group.** There were two versions of the online task. In the "TD version", participants also completed the CFMT and the AQ. ASD participants usually did the "ASD version", because their CFMT and AQ scores were already available from the lab. Participants of either group who had no such scores completed the TD version. So the file names and the trial-level `GROUP` column mark the **task version**. The participant's diagnostic **group** is the `group` column of `Participants_data_clean.csv`, which comes from the lab records.
- **De-identification.**
  - Platform IDs were replaced with codes: S01–S77 for analysed participants, X01–X05 for the others.
  - Lab participant numbers were replaced with codes 1001–1086. One free-text entry in the participant-number field was replaced with `name_removed`.
  - Timestamps, time zone, device, browser and screen information, session and completion codes, and original file paths and names were removed.
- **No response.** Trials with no response within 7 s have an empty response.
- **CFMT.** Some TD participants completed a different version of the CFMT. Their CFMT scores were excluded, and additional TD participants were recruited with the version used for the ASD group.
- **Not included:** clinical scores (ADOS-2, TONI-4), which are summarized in the paper.

## Stimuli

**The face images are not included.** They come from the PAL Face Database (Minear & Park, 2004; https://agingmind.utdallas.edu/download-stimuli/face-database/) and from UTKFace (Zhang et al., 2017; https://susanqq.github.io/UTKFace/, non-commercial research use only), and are available from those sources under their own terms. `Image.Name` gives the gender and chronological age of each face (e.g., `f23` = a 23-year-old female).

## License

Data: CC BY 4.0. Code: MIT.

## Citation

> Hartston, M., Mazuz, Y., Hadad, B. S., & Ganel, T. (in preparation). Precision and bias in facial age estimation in autism.

## Contact

Yarden Mazuz, Department of Psychology, Ben-Gurion University of the Negev. <!-- add email -->
