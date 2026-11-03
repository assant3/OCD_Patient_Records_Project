-- EDA Analysis

SELECT *
FROM ocd_patient_records.ocd_patient;

USE ocd_patient_records;

SELECT *
FROM ocd_patient_clean;

-- 1. Patients by gender: count, average score and share RAEDME

SELECT Gender, 
	COUNT(*) AS patient_count,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_patients,
    ROUND(AVG(ybocs_obsession), 2) AS avg_obsession_score,
    ROUND(AVG(ybocs_compulsion), 2) AS avg_compulsion_score,
    ROUND(AVG(ybocs_total), 2) AS avg_total_score
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL 
GROUP BY gender
ORDER BY patient_count DESC;
    


-- 2. Diagnoses per month with month-over-month change
WITH monthly AS (
  SELECT DATE_FORMAT(diagnosis_date, '%Y-%m-01') AS month_start,
         COUNT(*) AS patient_count
  FROM ocd_patient_clean
  WHERE data_quality_flag IS NULL
  GROUP BY 1
)
SELECT
  month_start,
  patient_count,
  patient_count - LAG(patient_count) OVER (ORDER BY month_start) AS mom_change,
  ROUND((patient_count - LAG(patient_count) OVER (ORDER BY month_start))
        * 100.0 / LAG(patient_count) OVER (ORDER BY month_start), 1) AS mom_pct_change
FROM monthly
ORDER BY month_start;

-- 2b. Yearly totals README
SELECT YEAR(diagnosis_date) AS diag_year, COUNT(*) AS patient_count
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY 1
ORDER BY 1;


-- 3. Ranking of obsession types README
SELECT obsession_type,
	COUNT(*) AS patient_count,
	ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_patients,
	ROUND(AVG(ybocs_obsession), 2)    AS avg_obsession_score,
	RANK() OVER (ORDER BY COUNT(*) DESC) AS ranking
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY obsession_type
ORDER BY patient_count DESC;


-- 4. Ranking of Compulsion types README
SELECT compulsion_type,
  COUNT(*) AS patient_count,
  ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_patients,
  ROUND(AVG(ybocs_compulsion), 2)   AS avg_compulsion_score,
  RANK() OVER (ORDER BY COUNT(*) DESC) AS ranking
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY compulsion_type
ORDER BY patient_count DESC;

-- 5. Severity distribution README
SELECT severity_band,
  COUNT(*) AS patient_count,
  ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 2) AS pct_of_patients
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY severity_band
ORDER BY FIELD(severity_band, 'Mild', 'Moderate', 'Severe', 'Extreme');

-- 6. Severity by age group
SELECT age_group,
  COUNT(*) AS patient_count,
  ROUND(AVG(ybocs_total), 2) AS avg_total_score,
  ROUND(AVG(symptom_duration_months), 1) AS avg_symptom_months
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY age_group
ORDER BY age_group;

-- 7. Depression and Anxiety vs severity README
SELECT depression, anxiety,
  COUNT(*) AS patient_count,
  ROUND(AVG(ybocs_total), 2) AS avg_total_score
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY depression, anxiety
ORDER BY avg_total_score DESC;

-- 8. Medication vs Severity README
SELECT medication,
  COUNT(*) AS patient_count,
  ROUND(AVG(ybocs_total), 2) AS avg_total_score,
  ROUND(MIN(ybocs_total), 0) AS min_score,
  ROUND(MAX(ybocs_total), 0) AS max_score
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY medication
ORDER BY avg_total_score DESC;

-- 9. Family history vs Severity and time with symptoms
SELECT family_history,
  COUNT(*) AS patient_count,
  ROUND(AVG(ybocs_total), 2) AS avg_total_score,
  ROUND(AVG(symptom_duration_months), 1) AS avg_symptom_months
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY family_history;

-- 10. Previous diagnosis vs Severity
SELECT previous_diagnosis,
  COUNT(*) AS patient_count,
  ROUND(AVG(ybocs_total), 2) AS avg_total_score
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY previous_diagnosis
ORDER BY patient_count DESC;

-- 11. Obsession and Compulsion pairings (cross-tab)
SELECT DISTINCT compulsion_type 
FROM ocd_patient_clean;

SELECT obsession_type,
  SUM(compulsion_type = 'Checking') AS checking,
  SUM(compulsion_type = 'Praying') AS praying,
  SUM(compulsion_type = 'Washing') AS washing,
  SUM(compulsion_type = 'Counting') AS counting,
  SUM(compulsion_type = 'Ordering') AS ordering,
  COUNT(*) AS total
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY obsession_type
ORDER BY total DESC;

-- 12. Time taken to diagnosis (symptom duration by age group) README
SELECT age_group,
  ROUND(AVG(symptom_duration_months), 1) AS avg_months_before_diag,
  ROUND(AVG(symptom_duration_months) / 12, 1) AS avg_years_before_diag,
  MIN(symptom_duration_months) AS shortest,
  MAX(symptom_duration_months) AS longest
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY age_group
ORDER BY age_group;

-- 13. Demographics(ethnicity and education) vs Severity
SELECT ethnicity, COUNT(*) AS patient_count,
	ROUND(AVG(ybocs_total), 2) AS avg_total_score
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY ethnicity
ORDER BY patient_count DESC;

SELECT education_level, COUNT(*) AS patient_count,
	ROUND(AVG(ybocs_total), 2) AS avg_total_score
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL
GROUP BY education_level
ORDER BY avg_total_score DESC;

-- 14. Summary README
SELECT
  COUNT(*) AS total_patients,
  ROUND(AVG(age), 1) AS avg_age,
  ROUND(AVG(ybocs_total), 2) AS avg_total_score,
  ROUND(AVG(symptom_duration_months), 1) AS avg_symptom_months,
  ROUND(SUM(depression = 'Yes') * 100.0 / COUNT(*), 1) AS pct_with_depression,
  ROUND(SUM(anxiety = 'Yes')    * 100.0 / COUNT(*), 1) AS pct_with_anxiety,
  ROUND(SUM(family_history = 'Yes') * 100.0 / COUNT(*), 1) AS pct_family_history
FROM ocd_patient_clean
WHERE data_quality_flag IS NULL;

SELECT MIN(diagnosis_date), MAX(diagnosis_date)
FROM ocd_patient_clean;

