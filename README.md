# OCD Patient Records: SQL Exploratory Data Analysis

An end-to-end SQL analysis of 1,500 OCD patient records in MySQL: cleaning and exploratory analysis of demographics, clinical severity, medication and time to diagnosis.

## Table of contents

- [Project Overview](#project-overview)
- [Data Cleaning](#data-cleaning)
- [Analysis Scope](#analysis-scope)
- [Exploratory Data Analysis](#exploratory-data-analysis)
- [Key Findings](#key-findings)
- [Recommendations](#recommendations)
- [Limitations](#limitations)
- [References](#references)

---

## Project Overview

This project explores a healthcare dataset of patients diagnosed with Obsessive-Compulsive Disorder (OCD). The goal is to describe who the patients are, how severe their symptoms are, and whether any patient characteristic (gender, age, comorbidity, medication, family history) is associated with higher severity or longer delays before diagnosis.

**Tools:** 
- MySQL (CTEs, window functions, conditional aggregation)
- MySQL Workbench

**Dataset:** 
- 1,500 patient records, 17 columns covering demographics, diagnosis date, symptom duration, obsession and compulsion types, Y-BOCS scores, depression and anxiety diagnoses, previous diagnoses, family history and medication.

**Headline result:** 
- Severity is almost identical across every group examined. The most consistent pattern is the long delay before diagnosis, about 10 years on average, for every age group. See [Limitations](#limitations) for why results should be read with caution.

**Files:** `ocd_patient.csv`, `OCD_Patient_Data_Cleaning_Project.sql`, `OCD_Patient_Data_EDA_Project.sql`

---

## Data Cleaning

The raw table (`ocd_patient`) is never modified. All cleaning is done on a copy (`ocd_patient_clean`).

| Step | Check | Result |
|---|---|---|
| 1 | Standardise column names (snake_case, no spaces or backticks) | Done |
| 2 | Convert `diagnosis_date` from text to `DATE` | Done |
| 3 | Trim whitespace in all text columns | Done |
| 4 | NULL check across all columns | No missing values |
| 5 | Treatment of `None` in `previous_diagnosis` and `medication` | Kept as a valid category (means no prior diagnosis / no medication), not missing data |
| 6 | Duplicate `Patient ID` check | IDs repeat, but rows belong to different patients (0 fully identical rows). Kept all rows and added a surrogate key `record_id` |
| 7 | Logic validation | 1 record has symptom duration longer than the patient's age; flagged and excluded from analysis |
| 8 | Feature engineering | Added `ybocs_total`, `age_group`, `severity_band` |

- 1,500 records, minus 1 flagged record = **1,499 patients.

```sql
CREATE TABLE ocd_patient_clean AS
SELECT * FROM ocd_patient;

-- Checking if there is true duplicates or only ID collisions
SELECT COUNT(*) AS fully_identical_rows
FROM (
SELECT patient_id, age, gender, ethnicity, marital_status, education_level,
         diagnosis_date, symptom_duration_months, previous_diagnosis,
         family_history, obsession_type, compulsion_type, ybocs_obsession,
         ybocs_compulsion, depression, anxiety, medication,
         COUNT(*) AS c
  FROM ocd_patient_clean
  GROUP BY 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17
  HAVING c > 1
) t;
-- Returned 0, therefore there is only ID collisions

-- Adding surrogate key for different patients with same patient ID
ALTER TABLE ocd_patient_clean
ADD COLUMN record_id INT AUTO_INCREMENT PRIMARY KEY FIRST;

-- Flagging illogical rows
ALTER TABLE ocd_patient_clean ADD COLUMN data_quality_flag VARCHAR(50) DEFAULT NULL;

UPDATE ocd_patient_clean
SET data_quality_flag = 'duration_exceeds_age'
WHERE symptom_duration_months > age * 12;
```

```sql
-- Adding derived columns for EDA
ALTER TABLE ocd_patient_clean
  ADD COLUMN ybocs_total INT,
  ADD COLUMN age_group VARCHAR(10),
  ADD COLUMN severity_band VARCHAR(10);

UPDATE ocd_patient_clean
SET ybocs_total = ybocs_obsession + ybocs_compulsion,
    age_group = CASE
        WHEN age BETWEEN 18 AND 29 THEN '18-29'
        WHEN age BETWEEN 30 AND 44 THEN '30-44'
        WHEN age BETWEEN 45 AND 59 THEN '45-59'
        ELSE '60+'
    END;

UPDATE ocd_patient_clean
SET severity_band = CASE
        WHEN ybocs_total <= 20 THEN 'Mild'
        WHEN ybocs_total <= 40 THEN 'Moderate'
        WHEN ybocs_total <= 60 THEN 'Severe'
        ELSE 'Extreme'
    END;
```

**Note on severity bands:** In this dataset each Y-BOCS subscale runs 0 to 40, so the combined score runs 0 to 80. The standard Y-BOCS uses 0 to 20 per subscale (0 to 40 total), so the clinical cut-offs do not transfer directly. The bands above are my own, equal-width groupings and are used for description only.

---

## Analysis Scope

**Questions this project answers**

1. What is the gender split and does severity differ by gender?
2. How has the number of diagnoses changed over time?
3. Which obsession and compulsion types are most common, and which score highest?
4. How is severity distributed across the patient group?
5. Do depression and anxiety diagnoses relate to OCD severity?
6. Do patients on different medications show different severity?
7. How long do patients live with symptoms before diagnosis, and does this vary by age?

**Scope and exclusions**

- Descriptive analysis only. No hypothesis tests or predictive modelling.
- All queries use `WHERE data_quality_flag IS NULL` to exclude the one flagged record.
- Counts use `COUNT(*)` because `patient_id` is not unique.

---

## Exploratory Data Analysis

### 1. Patients by gender, with average scores

```sql
SELECT gender,
  COUNT(*) AS patient_count,
  ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_patients,
  ROUND(AVG(ybocs_obsession), 2) AS avg_obsession_score,
  ROUND(AVG(ybocs_compulsion), 2) AS avg_compulsion_score,
  ROUND(AVG(ybocs_total), 2) AS avg_total_score
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY gender
ORDER BY patient_count DESC;
```

`SUM(COUNT(*)) OVER ()` outputs each group's share of the total in one pass, with no second table or join.

| Gender | Patients | % of patients | Avg obsession | Avg compulsion | Avg total |
|---|---|---|---|---|---|
| Male | 753 | 50.23 | 19.90 | 19.65 | 39.56 |
| Female | 746 | 49.77 | 20.20 | 19.58 | 39.78 |

### 2. Diagnoses per year

```sql
SELECT YEAR(diagnosis_date) AS diag_year, COUNT(*) AS patient_count
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY 1
ORDER BY 1;
```

| Year | 2013 | 2014 | 2015 | 2016 | 2017 | 2018 | 2019 | 2020 | 2021 | 2022 |
|---|---|---|---|---|---|---|---|---|---|---|
| Patients | 18 | 157 | 170 | 163 | 162 | 204 | 167 | 169 | 150 | 139 |

A month-over-month version using `LAG()` is also in the repo (`OCD_Patient_Data_EDA_Project.sql`):

```sql
WITH monthly AS (
  SELECT DATE_FORMAT(diagnosis_date, '%Y-%m-01') AS month_start,
         COUNT(*) AS patient_count
  FROM ocd_patient_clean
  WHERE data_quality_flag IS NULL
  GROUP BY 1
)
SELECT month_start, patient_count,
       patient_count - LAG(patient_count) OVER (ORDER BY month_start) AS mom_change,
       ROUND((patient_count - LAG(patient_count) OVER (ORDER BY month_start))
             * 100.0 / LAG(patient_count) OVER (ORDER BY month_start), 1) AS mom_pct_change
FROM monthly
ORDER BY month_start;
```

### 3. Obsession types, ranked

```sql
SELECT obsession_type,
  COUNT(*) AS patient_count,
  ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_patients,
  ROUND(AVG(ybocs_obsession), 2) AS avg_obsession_score,
  RANK() OVER (ORDER BY COUNT(*) DESC) AS ranking
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY obsession_type
ORDER BY patient_count DESC;
```

| Obsession type | Patients | % | Avg obsession score | Rank |
|---|---|---|---|---|
| Harm-related | 333 | 22.21 | 20.65 | 1 |
| Contamination | 306 | 20.41 | 19.67 | 2 |
| Religious | 302 | 20.15 | 19.24 | 3 |
| Symmetry | 280 | 18.68 | 19.67 | 4 |
| Hoarding | 278 | 18.55 | 21.01 | 5 |

### 4. Compulsion types, ranked

```sql
SELECT compulsion_type,
  COUNT(*) AS patient_count,
  ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_patients,
  ROUND(AVG(ybocs_compulsion), 2) AS avg_compulsion_score,
  RANK() OVER (ORDER BY COUNT(*) DESC) AS ranking
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY compulsion_type
ORDER BY patient_count DESC;
```

| Compulsion type | Patients | % | Avg compulsion score | Rank |
|---|---|---|---|---|
| Washing | 321 | 21.41 | 19.63 | 1 |
| Counting | 316 | 21.08 | 19.66 | 2 |
| Checking | 291 | 19.41 | 17.80 | 3 |
| Praying | 286 | 19.08 | 20.73 | 4 |
| Ordering | 285 | 19.01 | 20.23 | 5 |

### 5. Severity distribution

```sql
SELECT severity_band,
  COUNT(*) AS patient_count,
  ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_patients
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY severity_band
ORDER BY FIELD(severity_band, 'Mild', 'Moderate', 'Severe', 'Extreme');
```

`FIELD()` applies a logical order (Mild to Extreme) instead of alphabetical.

| Severity band | Patients | % |
|---|---|---|
| Mild (0-20) | 218 | 14.54 |
| Moderate (21-40) | 562 | 37.49 |
| Severe (41-60) | 524 | 34.96 |
| Extreme (61-80) | 195 | 13.01 |

### 6. Comorbidity: depression and anxiety vs severity

```sql
SELECT depression, anxiety,
  COUNT(*) AS patient_count,
  ROUND(AVG(ybocs_total), 2) AS avg_total_score
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY depression, anxiety
ORDER BY avg_total_score DESC;
```

| Depression | Anxiety | Patients | Avg total score |
|---|---|---|---|
| No | No | 349 | 39.87 |
| Yes | No | 399 | 39.68 |
| Yes | Yes | 372 | 39.60 |
| No | Yes | 379 | 39.53 |

### 7. Medication vs severity

```sql
SELECT
  medication,
  COUNT(*)                   AS patient_count,
  ROUND(AVG(ybocs_total), 2) AS avg_total_score,
  MIN(ybocs_total)           AS min_score,
  MAX(ybocs_total)           AS max_score
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY medication
ORDER BY avg_total_score DESC;
```

| Medication | Patients | Avg total score | Min | Max |
|---|---|---|---|---|
| Benzodiazepine | 386 | 40.61 | 2 | 79 |
| None | 386 | 39.68 | 1 | 78 |
| SNRI | 375 | 39.18 | 4 | 79 |
| SSRI | 352 | 39.15 | 2 | 79 |

### 8. Time to diagnosis by age group

```sql
SELECT age_group,
  ROUND(AVG(symptom_duration_months), 1) AS avg_months_before_diag,
  ROUND(AVG(symptom_duration_months) / 12, 1) AS avg_years_before_diag,
  MIN(symptom_duration_months) AS shortest,
  MAX(symptom_duration_months) AS longest
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY age_group
ORDER BY age_group;
```

| Age group | Avg months | Avg years | Shortest | Longest |
|---|---|---|---|---|
| 18-29 | 123.1 | 10.3 | 7 | 239 |
| 30-44 | 123.9 | 10.3 | 6 | 240 |
| 45-59 | 117.3 | 9.8 | 6 | 239 |
| 60+ | 122.7 | 10.2 | 6 | 238 |

### 9. Summary 

```sql
SELECT
  COUNT(*) AS total_patients,
  ROUND(AVG(age), 1) AS avg_age,
  ROUND(AVG(ybocs_total), 2) AS avg_total_score,
  ROUND(AVG(symptom_duration_months), 1) AS avg_symptom_months,
  ROUND(SUM(depression = 'Yes') * 100.0 / COUNT(*), 1) AS pct_with_depression,
  ROUND(SUM(anxiety = 'Yes') * 100.0 / COUNT(*), 1) AS pct_with_anxiety,
  ROUND(SUM(family_history = 'Yes') * 100.0 / COUNT(*), 1) AS pct_family_history
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL;
```

| Patients | Avg age | Avg total score | Avg symptom months | Depression | Anxiety | Family history |
|---|---|---|---|---|---|---|
| 1,499 | 46.8 | 39.67 | 121.7 | 51.4% | 50.1% | 50.6% |

---

## Key Findings

1. **The patient group is evenly split by gender and severity is the same for both.** Males are 50.2% and females 49.8% of patients. Average total scores differ by 0.22 points (39.56 vs 39.78), which is negligible on an 80-point scale.
2. **Most patients fall in the middle severity bands.** 72.5% of patients are Moderate or Severe (562 + 524 of 1,499). Mild (14.5%) and Extreme (13.0%) cases are the minority. The average total score is 39.67.
3. **Comorbidity does not appear to change severity.** Roughly half the patients have depression (51.4%) and half have anxiety (50.1%), but average scores range only from 39.53 to 39.87 across all four depression/anxiety combinations, a spread of 0.34 points.
4. **Patients wait about 10 years before diagnosis, in every age group.** The average is 121.7 months (about 10.1 years), and group averages range only from 9.8 to 10.3 years. This is the most consistent pattern in the data.
5. **Harm-related obsessions and washing compulsions are the most common**, but only narrowly. Harm-related (22.2%) leads contamination (20.4%) by under two percentage points, and washing (21.4%) leads counting (21.1%) by less than one.
6. **The widest score gaps are by symptom type, not demographics.** Hoarding has the highest average obsession score (21.01) and religious the lowest (19.24). Praying has the highest average compulsion score (20.73) and checking the lowest (17.80), a gap of about 3 points. Even so, the gaps are small relative to the 0-40 scale.
7. **Benzodiazepine patients score highest on average.** Their average total (40.61) is about 1.5 points above patients on an SSRI (39.15) and about 0.9 above patients on no medication (39.68). This is a difference between groups at one point in time, not evidence about how well any treatment works.
8. **Diagnoses peaked in 2018 (204 patients)** and then declined to 139 in 2022. The 2013 figure (18) is likely a partial year of data.

---

## Recommendations

1. **Look at the diagnosis delay first.** A 10-year gap between symptom onset and diagnosis is the clearest pattern in the data and appears in every age group. If this reflects real practice, earlier screening and clinician awareness are the most likely place to improve outcomes.
2. **Do not target services by demographics or comorbidity alone.** Gender, age group, depression and anxiety status showed almost no difference in severity, so these characteristics should not be used on their own to prioritise patients.
3. **Review benzodiazepine prescribing with more clinical context.** Benzodiazepine patients had the highest average severity. Collecting prescribing reasons and a baseline score would show whether this reflects who gets prescribed the drug or something else.
4. **Capture outcomes over time.** Repeat Y-BOCS scores per patient would allow before-and-after comparisons and make medication analysis meaningful.
5. **Fix identifier handling at source.** Repeated patient IDs make it impossible to track an individual reliably. A unique patient key should be enforced at data entry.

---

## Limitations

- **The data appears synthetic or simulated.** Distributions are close to uniform (an even gender split, evenly spread obsession and compulsion types, nearly identical scores across groups), which is uncommon in real clinical data. Findings should not be generalised to real patients.
- **Cross-sectional data.** Each patient has one score at one point in time, so the analysis cannot say whether any medication or treatment works, or what causes higher severity.
- **No statistical testing.** Differences are described, not tested. Many of the gaps reported (for example, 0.22 points between genders) are probably within normal variation.
- **Non-standard Y-BOCS scale.** Subscales run 0-40 instead of the standard 0-20, so the severity bands are custom and not comparable to clinical Y-BOCS categories.
- **Non-unique patient IDs.** Repeated IDs belong to different patients. A surrogate key was added, but it is unknown whether any records genuinely represent the same person.
- **One excluded record.** One record with symptom duration longer than the patient's age was removed from the analysis rather than corrected.
- **Partial first year.** 2013 contains only 18 diagnoses, which probably reflects when data collection began, so it should not be compared with full years.


---

## References
- MySQL Reference Manual: [Window Functions](https://dev.mysql.com/doc/refman/8.0/en/window-functions.html)
- Dataset: [My Data Projects](https://drive.google.com/uc?export=download&id=17SjBCn-zbZscfdiCvLA8vY0MRqIkQ-mX)
- [My Data Projects](https://www.youtube.com/watch?v=SBoGpyCyx-0&t=214s)
