-- Data Cleaning
USE ocd_patient_records;

CREATE TABLE ocd_patient_clean AS
SELECT * 
FROM ocd_patient;

SELECT * FROM ocd_patient_clean;

-- Standardising the column names for easier analysis
ALTER TABLE ocd_patient_clean
RENAME COLUMN `Patient ID` TO patient_id,
RENAME COLUMN `Age` TO age,
RENAME COLUMN `Gender` TO gender,
RENAME COLUMN `Ethnicity` TO ethnicity,
RENAME COLUMN `Marital Status` TO marital_status,
RENAME COLUMN `Education Level` TO education_level,
RENAME COLUMN `OCD Diagnosis Date` TO diagnosis_date,
RENAME COLUMN `Duration of Symptoms (months)` TO symptom_duration_months,
RENAME COLUMN `Previous Diagnoses` TO previous_diagnosis,
RENAME COLUMN `Family History of OCD` TO family_history,
RENAME COLUMN `Obsession Type` TO obsession_type,
RENAME COLUMN `Compulsion Type` TO compulsion_type,
RENAME COLUMN `Y-BOCS Score (Obsessions)` TO ybocs_obsession,
RENAME COLUMN `Y-BOCS Score (Compulsions)` TO ybocs_compulsion,
RENAME COLUMN `Depression Diagnosis` TO depression,
RENAME COLUMN `Anxiety Diagnosis` TO anxiety,
RENAME COLUMN `Medications` TO medication;


-- Checking diagnosis date structure
SELECT diagnosis_date
FROM ocd_patient_clean
LIMIT 5;

ALTER TABLE ocd_patient_clean 
MODIFY COLUMN diagnosis_date DATE;

-- Trimming whitespaces
UPDATE ocd_patient_clean
SET gender = TRIM(gender),
	ethnicity = TRIM(ethnicity),
    marital_status = TRIM(marital_status),
    education_level = TRIM(education_level),
    previous_diagnosis = TRIM(previous_diagnosis),
    family_history = TRIM(family_history),
    obsession_type = TRIM(obsession_type),
    compulsion_type = TRIM(compulsion_type),
    depression = TRIM(depression),
    anxiety = TRIM(anxiety),
    medication = TRIM(medication); 
    
-- Handling None and blank values
UPDATE ocd_patient_clean
SET previous_diagnosis = 'None'
WHERE previous_diagnosis IS NULL OR previous_diagnosis = ''; #5 rows

UPDATE ocd_patient_clean
SET medication = 'None'
WHERE medication IS NULL OR medication = ''; 

-- Checking for NULL values 
SELECT SUM(patient_id IS NULL) AS null_patient_id,
	SUM(age IS NULL) AS null_age, 
    SUM(gender IS NULL) AS null_gender,
    SUM(diagnosis_date IS NULL) AS null_diagnosis_date, 
    SUM(ybocs_obsession IS NULL) AS null_ybocs_obsession,
    SUM(ybocs_compulsion IS NULL) AS null_ybocs_compulsion,
    SUM(previous_diagnosis IS NULL) AS null_prev_diagnosis,
    SUM(medication IS NULL) AS null_medication
FROM ocd_patient_clean; #all returned 0

-- Identifying duplicates 
SELECT patient_id, COUNT(*) AS occurrences
FROM ocd_patient_clean
GROUP BY patient_id
HAVING COUNT(*) > 1
ORDER BY occurrences DESC;

#Checking if they are true duplicates or only ID collisions
SELECT COUNT(*) AS fully_identical_rows 
FROM(
SELECT patient_id, age, gender, ethnicity, marital_status,
	education_level, diagnosis_date, symptom_duration_months,
    previous_diagnosis, family_history, obsession_type,
    compulsion_type, ybocs_obsession, ybocs_compulsion,
    depression, anxiety, medication,
    COUNT(*) AS c
FROM ocd_patient_clean
GROUP BY 1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17
HAVING c > 1
)
t; #0 returned fully indentical 

#Looking at ID collisions
SELECT *
FROM ocd_patient_clean
WHERE patient_id IN (
	SELECT patient_id
    FROM ocd_patient_clean
    GROUP BY patient_id
    HAVING COUNT(*) > 1
    )
ORDER BY patient_id
LIMIT 20;

-- Adding surrogate key for different patients with same patient ID 
ALTER TABLE ocd_patient_clean
ADD COLUMN record_id INT AUTO_INCREMENT PRIMARY KEY FIRST;

-- row for where symptom duration exceeds age 
ALTER TABLE ocd_patient_clean
ADD COLUMN data_quality_flag VARCHAR(50) DEFAULT NULL;

UPDATE ocd_patient_clean
SET data_quality_flag = 'duration_exceeds_age'
WHERE symptom_duration_months > age * 12; #exclude flagged rows in analysis 

-- Adding derived columns for EDA 
ALTER TABLE ocd_patient_clean
ADD COLUMN ybocs_total INT,
ADD COLUMN age_group VARCHAR(10),
ADD COLUMN severity_band VARCHAR(10);

UPDATE ocd_patient_clean
SET ybocs_total = ybocs_obsession + ybocs_compulsion,
	age_group = 
    CASE
		WHEN age BETWEEN 18 AND 29 THEN '18-29'
        WHEN age BETWEEN 30 AND 44 THEN '30-44'
        WHEN age BETWEEN 45 AND 59 THEN '45-59'
        ELSE '60+'
	END;
    
UPDATE ocd_patient_clean
SET severity_band =
	CASE
		WHEN ybocs_total <= 20 THEN 'Mild'
        WHEN ybocs_total <= 40 THEN 'Moderate'
        WHEN ybocs_total <= 60 THEN 'Severe'
        ELSE 'Extreme' 
	END;
    
SET sql_safe_updates =1;

SELECT *
FROM ocd_patient_clean
LIMIT 10;

SELECT COUNT(*) AS final_row_count
FROM ocd_patient_clean; #1500 final row count
