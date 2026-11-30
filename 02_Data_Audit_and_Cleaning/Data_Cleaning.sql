/* ==========================================================================
   PROJECT 2 - HOTEL BOOKING CANCELLATION MONITORING
   DATA CLEANING IN SNOWFLAKE   (database: HOTEL_AUDIT_DB)

   Run this file AFTER the data audit file (1_Snowflake_Data_Audit.sql).
   You still upload the 4 files yourself (same tables as in the audit file).

   What this file does:
     - It READS your 4 uploaded tables. It NEVER changes them.
     - It builds NEW clean tables from them. It contains no INSERT, COPY or PUT command.

   The file has 7 steps. Run them one at a time (select the lines, press Run):
     STEP 1  Settings: which database and schema to use
     STEP 2  Check the starting point
     STEP 3  Prepare: 3 temporary helper views (all columns as text)
     STEP 4  Clean, in small parts (4A to 4D). This builds the clean tables
     STEP 5  Check the clean data, in 4 small parts (5A to 5D). Every result must say MATCH
     STEP 6  Cleaning log: every rule and how many rows it changed
     STEP 7  Summary queries for your report

   What is created:
     Temporary (they disappear when you close the worksheet):
        C_BOOKINGS_TEXT, C_COUNTRY_TEXT, C_CALENDAR_TEXT      helper views
        CLEAN_B1_TYPED, CLEAN_B2_DERIVED                       working tables
     Permanent (stay in HOTEL_AUDIT_DB.PUBLIC):
        CLEAN_COUNTRY, CLEAN_CALENDAR                          cleaned lookup tables
        CLEAN_BOOKINGS                                         the clean bookings table (use this for analysis)
        CLEAN_BOOKINGS_NODUP                                   the same, with the duplicate copies left out (view)

   The cleaning rules (R1 to R10):
     R1  The words NULL and NA (agent, company, country, children) become real empty values
     R2  Text columns become real numbers and dates
     R3  arrival_date is built from year + month name + day
     R4  Price per night (adr): negative or above 1000 -> adr_clean is empty. Zero is kept and flagged
     R5  Zero adults, zero guests, zero nights: kept and flagged in dq_flags, not deleted
     R6  Exact duplicate rows: flagged, NOT deleted. [OWNER DECISION] which version to use
     R7  Helper columns: total_nights, total_guests, lead_time_band, room_type_changed, has_agent, has_company
     R8  booking_key: the source has no booking ID, so one is created
     R9  Country name and continent come from the lookup. Weekday and season come from the calendar
     R10 revenue_estimate = adr_clean x total_nights (an estimate, not money received)

   How to read the checks in STEP 5:
     found = what Snowflake finds in the clean data, expected = what it should be, result = MATCH or DIFFERENT.
   ========================================================================== */

/* ==========================================================================
   STEP 1: SETTINGS
   ========================================================================== */

USE DATABASE HOTEL_AUDIT_DB;
USE SCHEMA PUBLIC;                


/* ==========================================================================
   STEP 2: CHECK THE STARTING POINT
   ========================================================================== */
-- 2. Look at the first rows of the country table.

SELECT * FROM COUNTRY_LOOKUP LIMIT 5;




/* ==========================================================================
   STEP 3: PREPARE (run 3a, ONE of 3b-A / 3b-B, and 3c)
   These views turn every column into text, so the cleaning works whatever type
   Snowflake chose when you uploaded the files.
   ========================================================================== */

-- 3a. C_BOOKINGS_TEXT = both hotels in one list, every column as text.
--     Three helper columns are added at the end: row_signature (all 32 values joined into one text,
--     used to find exact copies), arrival_month_no and arrival_date_text.
CREATE OR REPLACE TEMPORARY VIEW C_BOOKINGS_TEXT AS
WITH both_hotels AS (
  SELECT 'RESORT' AS source_file,
         COALESCE(CAST(hotel AS VARCHAR), 'NULL') AS hotel,
         COALESCE(CAST(is_canceled AS VARCHAR), 'NULL') AS is_canceled,
         COALESCE(CAST(lead_time AS VARCHAR), 'NULL') AS lead_time,
         COALESCE(CAST(arrival_date_year AS VARCHAR), 'NULL') AS arrival_date_year,
         COALESCE(CAST(arrival_date_month AS VARCHAR), 'NULL') AS arrival_date_month,
         COALESCE(CAST(arrival_date_week_number AS VARCHAR), 'NULL') AS arrival_date_week_number,
         COALESCE(CAST(arrival_date_day_of_month AS VARCHAR), 'NULL') AS arrival_date_day_of_month,
         COALESCE(CAST(stays_in_weekend_nights AS VARCHAR), 'NULL') AS stays_in_weekend_nights,
         COALESCE(CAST(stays_in_week_nights AS VARCHAR), 'NULL') AS stays_in_week_nights,
         COALESCE(CAST(adults AS VARCHAR), 'NULL') AS adults,
         COALESCE(CAST(children AS VARCHAR), 'NA') AS children,
         COALESCE(CAST(babies AS VARCHAR), 'NULL') AS babies,
         COALESCE(CAST(meal AS VARCHAR), 'NULL') AS meal,
         COALESCE(CAST(country AS VARCHAR), 'NULL') AS country,
         COALESCE(CAST(market_segment AS VARCHAR), 'NULL') AS market_segment,
         COALESCE(CAST(distribution_channel AS VARCHAR), 'NULL') AS distribution_channel,
         COALESCE(CAST(is_repeated_guest AS VARCHAR), 'NULL') AS is_repeated_guest,
         COALESCE(CAST(previous_cancellations AS VARCHAR), 'NULL') AS previous_cancellations,
         COALESCE(CAST(previous_bookings_not_canceled AS VARCHAR), 'NULL') AS previous_bookings_not_canceled,
         COALESCE(CAST(reserved_room_type AS VARCHAR), 'NULL') AS reserved_room_type,
         COALESCE(CAST(assigned_room_type AS VARCHAR), 'NULL') AS assigned_room_type,
         COALESCE(CAST(booking_changes AS VARCHAR), 'NULL') AS booking_changes,
         COALESCE(CAST(deposit_type AS VARCHAR), 'NULL') AS deposit_type,
         COALESCE(CAST(agent AS VARCHAR), 'NULL') AS agent,
         COALESCE(CAST(company AS VARCHAR), 'NULL') AS company,
         COALESCE(CAST(days_in_waiting_list AS VARCHAR), 'NULL') AS days_in_waiting_list,
         COALESCE(CAST(customer_type AS VARCHAR), 'NULL') AS customer_type,
         COALESCE(CAST(adr AS VARCHAR), 'NULL') AS adr,
         COALESCE(CAST(required_car_parking_spaces AS VARCHAR), 'NULL') AS required_car_parking_spaces,
         COALESCE(CAST(total_of_special_requests AS VARCHAR), 'NULL') AS total_of_special_requests,
         COALESCE(CAST(reservation_status AS VARCHAR), 'NULL') AS reservation_status,
         COALESCE(CAST(reservation_status_date AS VARCHAR), 'NULL') AS reservation_status_date
  FROM RESORT_HOTEL_H1
  UNION ALL
  SELECT 'CITY' AS source_file,
         COALESCE(CAST(hotel AS VARCHAR), 'NULL') AS hotel,
         COALESCE(CAST(is_canceled AS VARCHAR), 'NULL') AS is_canceled,
         COALESCE(CAST(lead_time AS VARCHAR), 'NULL') AS lead_time,
         COALESCE(CAST(arrival_date_year AS VARCHAR), 'NULL') AS arrival_date_year,
         COALESCE(CAST(arrival_date_month AS VARCHAR), 'NULL') AS arrival_date_month,
         COALESCE(CAST(arrival_date_week_number AS VARCHAR), 'NULL') AS arrival_date_week_number,
         COALESCE(CAST(arrival_date_day_of_month AS VARCHAR), 'NULL') AS arrival_date_day_of_month,
         COALESCE(CAST(stays_in_weekend_nights AS VARCHAR), 'NULL') AS stays_in_weekend_nights,
         COALESCE(CAST(stays_in_week_nights AS VARCHAR), 'NULL') AS stays_in_week_nights,
         COALESCE(CAST(adults AS VARCHAR), 'NULL') AS adults,
         COALESCE(CAST(children AS VARCHAR), 'NA') AS children,
         COALESCE(CAST(babies AS VARCHAR), 'NULL') AS babies,
         COALESCE(CAST(meal AS VARCHAR), 'NULL') AS meal,
         COALESCE(CAST(country AS VARCHAR), 'NULL') AS country,
         COALESCE(CAST(market_segment AS VARCHAR), 'NULL') AS market_segment,
         COALESCE(CAST(distribution_channel AS VARCHAR), 'NULL') AS distribution_channel,
         COALESCE(CAST(is_repeated_guest AS VARCHAR), 'NULL') AS is_repeated_guest,
         COALESCE(CAST(previous_cancellations AS VARCHAR), 'NULL') AS previous_cancellations,
         COALESCE(CAST(previous_bookings_not_canceled AS VARCHAR), 'NULL') AS previous_bookings_not_canceled,
         COALESCE(CAST(reserved_room_type AS VARCHAR), 'NULL') AS reserved_room_type,
         COALESCE(CAST(assigned_room_type AS VARCHAR), 'NULL') AS assigned_room_type,
         COALESCE(CAST(booking_changes AS VARCHAR), 'NULL') AS booking_changes,
         COALESCE(CAST(deposit_type AS VARCHAR), 'NULL') AS deposit_type,
         COALESCE(CAST(agent AS VARCHAR), 'NULL') AS agent,
         COALESCE(CAST(company AS VARCHAR), 'NULL') AS company,
         COALESCE(CAST(days_in_waiting_list AS VARCHAR), 'NULL') AS days_in_waiting_list,
         COALESCE(CAST(customer_type AS VARCHAR), 'NULL') AS customer_type,
         COALESCE(CAST(adr AS VARCHAR), 'NULL') AS adr,
         COALESCE(CAST(required_car_parking_spaces AS VARCHAR), 'NULL') AS required_car_parking_spaces,
         COALESCE(CAST(total_of_special_requests AS VARCHAR), 'NULL') AS total_of_special_requests,
         COALESCE(CAST(reservation_status AS VARCHAR), 'NULL') AS reservation_status,
         COALESCE(CAST(reservation_status_date AS VARCHAR), 'NULL') AS reservation_status_date
  FROM CITY_HOTEL_H2
)
SELECT *,
       hotel || '|' || is_canceled || '|' || lead_time || '|' || arrival_date_year || '|' || arrival_date_month || '|' || arrival_date_week_number || '|' || arrival_date_day_of_month || '|' || stays_in_weekend_nights || '|' || stays_in_week_nights || '|' || adults || '|' || children || '|' || babies || '|' || meal || '|' || country || '|' || market_segment || '|' || distribution_channel || '|' || is_repeated_guest || '|' || previous_cancellations || '|' || previous_bookings_not_canceled || '|' || reserved_room_type || '|' || assigned_room_type || '|' || booking_changes || '|' || deposit_type || '|' || agent || '|' || company || '|' || days_in_waiting_list || '|' || customer_type || '|' || adr || '|' || required_car_parking_spaces || '|' || total_of_special_requests || '|' || reservation_status || '|' || reservation_status_date AS row_signature,
       CASE arrival_date_month WHEN 'January' THEN 1 WHEN 'February' THEN 2 WHEN 'March' THEN 3 WHEN 'April' THEN 4 WHEN 'May' THEN 5 WHEN 'June' THEN 6 WHEN 'July' THEN 7 WHEN 'August' THEN 8 WHEN 'September' THEN 9 WHEN 'October' THEN 10 WHEN 'November' THEN 11 WHEN 'December' THEN 12 END AS arrival_month_no,
       arrival_date_year || '-' || LPAD(CAST(CASE arrival_date_month WHEN 'January' THEN 1 WHEN 'February' THEN 2 WHEN 'March' THEN 3 WHEN 'April' THEN 4 WHEN 'May' THEN 5 WHEN 'June' THEN 6 WHEN 'July' THEN 7 WHEN 'August' THEN 8 WHEN 'September' THEN 9 WHEN 'October' THEN 10 WHEN 'November' THEN 11 WHEN 'December' THEN 12 END AS VARCHAR), 2, '0') || '-' || LPAD(arrival_date_day_of_month, 2, '0') AS arrival_date_text
FROM both_hotels;

-- 3b-A. C_COUNTRY_TEXT = the country table as text. Run this one if 2b showed COUNTRY_CODE.
CREATE OR REPLACE TEMPORARY VIEW C_COUNTRY_TEXT AS
SELECT COALESCE(CAST(c1 AS VARCHAR), 'NULL') AS country_code,
       COALESCE(CAST(c2 AS VARCHAR), 'Unknown') AS country_name,
       COALESCE(CAST(c3 AS VARCHAR), 'Unknown') AS continent
FROM COUNTRY_LOOKUP;

-- 3b-B. Run this one INSTEAD of 3b-A only if 2b showed columns named C1, C2, C3.
--       (the first row then holds the header words, and this statement skips it)
CREATE OR REPLACE TEMPORARY VIEW C_COUNTRY_TEXT AS
SELECT COALESCE(CAST(C1 AS VARCHAR), 'NULL') AS country_code,
       COALESCE(CAST(C2 AS VARCHAR), 'Unknown') AS country_name,
       COALESCE(CAST(C3 AS VARCHAR), 'Unknown') AS continent
FROM COUNTRY_LOOKUP
WHERE C1 <> 'country_code';

-- 3c. C_CALENDAR_TEXT = the calendar columns we need, as text
CREATE OR REPLACE TEMPORARY VIEW C_CALENDAR_TEXT AS
SELECT COALESCE(CAST(date AS VARCHAR), 'NULL') AS calendar_date,
       COALESCE(CAST(month_name AS VARCHAR), 'NULL') AS month_name,
       COALESCE(CAST(weekday_name AS VARCHAR), 'NULL') AS weekday_name,
       COALESCE(CAST(is_weekend AS VARCHAR), 'NULL') AS is_weekend,
       COALESCE(CAST(season AS VARCHAR), 'NULL') AS season
FROM CALENDAR;

/* ==========================================================================
   STEP 4: CLEAN, IN SMALL PARTS
   ========================================================================== */

-- 4A. Clean lookup tables (new permanent tables)
-- 4A-1. CLEAN_COUNTRY: the country list. The code NULL is kept so that bookings with an unknown country find a row.
CREATE OR REPLACE TABLE CLEAN_COUNTRY AS
SELECT country_code, country_name, continent FROM C_COUNTRY_TEXT;

-- 4A-2. CLEAN_CALENDAR: one row per day, with real dates and numbers (rule R2)
CREATE OR REPLACE TABLE CLEAN_CALENDAR AS
SELECT TRY_CAST(calendar_date AS DATE) AS calendar_date,
       month_name,
       weekday_name,
       TRY_CAST(is_weekend AS INTEGER) AS is_weekend,
       season
FROM C_CALENDAR_TEXT;

-- 4B. Clean the bookings (3 small working steps, then the final table)
-- 4B-1. TYPE THE COLUMNS (rules R1, R2, R8 part 1, R6 part 1)
--       The words NULL and NA become real empty values. Text becomes numbers and dates.
--       Two counters are added: source_row_no numbers the rows of each file,
--       dup_seq is 1 for the first copy of a row and 2, 3... for exact copies of it (same row_signature).
CREATE OR REPLACE TEMPORARY TABLE CLEAN_B1_TYPED AS
WITH numbered AS (
  SELECT t.*,
         ROW_NUMBER() OVER (PARTITION BY source_file ORDER BY row_signature) AS source_row_no,
         ROW_NUMBER() OVER (PARTITION BY row_signature ORDER BY source_file) AS dup_seq
  FROM C_BOOKINGS_TEXT t
)
SELECT source_file, source_row_no, dup_seq, hotel,
       TRY_CAST(is_canceled AS INTEGER) AS is_canceled,
       TRY_CAST(lead_time AS INTEGER) AS lead_time,
       TRY_CAST(arrival_date_year AS INTEGER) AS arrival_year,
       arrival_date_month AS arrival_month_name,
       arrival_month_no,
       TRY_CAST(arrival_date_week_number AS INTEGER) AS arrival_week_no,
       TRY_CAST(arrival_date_day_of_month AS INTEGER) AS arrival_day,
       TRY_CAST(stays_in_weekend_nights AS INTEGER) AS weekend_nights,
       TRY_CAST(stays_in_week_nights AS INTEGER) AS week_nights,
       TRY_CAST(adults AS INTEGER) AS adults,
       TRY_CAST(children AS INTEGER) AS children,
       TRY_CAST(babies AS INTEGER) AS babies,
       meal,
       NULLIF(country, 'NULL') AS country_code,
       country AS country_raw,
       market_segment,
       distribution_channel,
       TRY_CAST(is_repeated_guest AS INTEGER) AS is_repeated_guest,
       TRY_CAST(previous_cancellations AS INTEGER) AS previous_cancellations,
       TRY_CAST(previous_bookings_not_canceled AS INTEGER) AS previous_bookings_not_canceled,
       reserved_room_type,
       assigned_room_type,
       TRY_CAST(booking_changes AS INTEGER) AS booking_changes,
       deposit_type,
       NULLIF(agent, 'NULL') AS agent_id,
       NULLIF(company, 'NULL') AS company_id,
       TRY_CAST(days_in_waiting_list AS INTEGER) AS days_in_waiting_list,
       customer_type,
       TRY_CAST(adr AS DECIMAL(10,2)) AS adr_original,
       TRY_CAST(required_car_parking_spaces AS INTEGER) AS parking_spaces,
       TRY_CAST(total_of_special_requests AS INTEGER) AS special_requests,
       reservation_status,
       TRY_CAST(reservation_status_date AS DATE) AS reservation_status_date
FROM numbered;

-- Look: it must still have 119,390 rows
SELECT COUNT(*) AS rows_after_4B1, 119390 AS expected FROM CLEAN_B1_TYPED;

-- 4B-2. ADD THE DERIVED COLUMNS (rules R3, R4, R7)
--       arrival date, total nights, total guests, price flags and the lead time band.
CREATE OR REPLACE TEMPORARY TABLE CLEAN_B2_DERIVED AS
SELECT t.*,
       TRY_CAST(CAST(arrival_year AS VARCHAR) || '-' || LPAD(CAST(arrival_month_no AS VARCHAR), 2, '0') || '-' || LPAD(CAST(arrival_day AS VARCHAR), 2, '0') AS DATE) AS arrival_date,
       weekend_nights + week_nights AS total_nights,
       adults + COALESCE(children, 0) + babies AS total_guests,
       CASE WHEN adr_original BETWEEN 0 AND 1000 THEN adr_original END AS adr_clean,
       CASE WHEN adr_original < 0 THEN 'NEGATIVE'
            WHEN adr_original = 0 THEN 'ZERO'
            WHEN adr_original > 1000 THEN 'EXTREME'
            ELSE 'OK' END AS adr_flag,
       CASE WHEN lead_time <= 30 THEN '0-30'
            WHEN lead_time <= 90 THEN '31-90'
            WHEN lead_time <= 180 THEN '91-180'
            WHEN lead_time <= 365 THEN '181-365'
            ELSE '366+' END AS lead_time_band
FROM CLEAN_B1_TYPED t;

-- Look: the price flags (OK 117,429 / ZERO 1,959 / NEGATIVE 1 / EXTREME 1)
SELECT adr_flag, COUNT(*) AS rows_count FROM CLEAN_B2_DERIVED GROUP BY adr_flag ORDER BY rows_count DESC;

-- 4B-3. BUILD THE FINAL TABLE CLEAN_BOOKINGS (rules R5, R6, R7, R8, R9, R10)
--       It adds the booking key, the country name and continent, the weekday and season,
--       the flags, the revenue estimate and dq_flags (a text that lists every problem of the row).
CREATE OR REPLACE TABLE CLEAN_BOOKINGS AS
SELECT b.source_file || '-' || LPAD(CAST(b.source_row_no AS VARCHAR), 6, '0') AS booking_key,
       b.source_file,
       b.hotel,
       b.is_canceled,
       b.reservation_status,
       b.reservation_status_date,
       b.lead_time,
       b.lead_time_band,
       b.arrival_date,
       b.arrival_year,
       b.arrival_month_no,
       b.arrival_month_name,
       b.arrival_week_no,
       b.arrival_day,
       cal.weekday_name AS arrival_weekday,
       cal.season AS arrival_season,
       cal.is_weekend AS arrival_is_weekend,
       b.weekend_nights,
       b.week_nights,
       b.total_nights,
       b.adults,
       b.children,
       b.babies,
       b.total_guests,
       b.meal,
       b.country_code,
       COALESCE(c.country_name, 'Unknown') AS country_name,
       COALESCE(c.continent, 'Unknown') AS continent,
       b.market_segment,
       b.distribution_channel,
       b.customer_type,
       b.deposit_type,
       b.is_repeated_guest,
       b.previous_cancellations,
       b.previous_bookings_not_canceled,
       b.reserved_room_type,
       b.assigned_room_type,
       CASE WHEN b.reserved_room_type <> b.assigned_room_type THEN 1 ELSE 0 END AS room_type_changed,
       b.booking_changes,
       b.days_in_waiting_list,
       b.parking_spaces,
       b.special_requests,
       b.agent_id,
       CASE WHEN b.agent_id IS NULL THEN 0 ELSE 1 END AS has_agent,
       b.company_id,
       CASE WHEN b.company_id IS NULL THEN 0 ELSE 1 END AS has_company,
       b.adr_original,
       b.adr_clean,
       b.adr_flag,
       CAST(b.adr_clean * b.total_nights AS DECIMAL(12,2)) AS revenue_estimate,
       CASE WHEN b.dup_seq > 1 THEN 1 ELSE 0 END AS is_duplicate_row,
       NULLIF(RTRIM(COALESCE(CASE WHEN b.adults = 0 THEN 'ZERO_ADULTS|' END, '')
                    || COALESCE(CASE WHEN b.total_guests = 0 THEN 'ZERO_GUESTS|' END, '')
                    || COALESCE(CASE WHEN b.total_nights = 0 THEN 'ZERO_NIGHTS|' END, '')
                    || COALESCE(CASE WHEN b.adr_flag <> 'OK' THEN 'ADR_' || b.adr_flag || '|' END, '')
                    || COALESCE(CASE WHEN b.dup_seq > 1 THEN 'DUPLICATE|' END, ''), '|'), '') AS dq_flags
FROM CLEAN_B2_DERIVED b
LEFT JOIN CLEAN_COUNTRY c ON c.country_code = b.country_raw
LEFT JOIN CLEAN_CALENDAR cal ON cal.calendar_date = b.arrival_date;

-- 4C. The version without duplicate copies (a view: it keeps the first copy of every row).
--     [OWNER DECISION] Use CLEAN_BOOKINGS (all rows) or CLEAN_BOOKINGS_NODUP (first copy only).
CREATE OR REPLACE VIEW CLEAN_BOOKINGS_NODUP AS
SELECT * FROM CLEAN_BOOKINGS WHERE is_duplicate_row = 0;

-- 4D. Look at the result: the first 5 rows of the clean table
SELECT * FROM CLEAN_BOOKINGS ORDER BY booking_key LIMIT 5;

/* ==========================================================================
   STEP 5: CHECK THE CLEAN DATA, IN 4 SMALL PARTS (29 checks)
   Run each part on its own: click inside the query and press Run. Every result must say MATCH.
   ========================================================================== */

-- 5A. ROWS AND KEYS (7 checks)
-- Did we keep every booking, and does every booking have a unique key?
SELECT check_no, check_name, found, expected,
       CASE WHEN ABS(found - expected) < 0.005 THEN 'MATCH' ELSE 'DIFFERENT' END AS result
FROM (
  SELECT 1 AS check_no, 'Rows in CLEAN_BOOKINGS' AS check_name, COUNT(*) AS found, 119390 AS expected
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 2, 'Rows in CLEAN_BOOKINGS_NODUP (rows minus duplicate copies)', COUNT(*), 87396
  FROM CLEAN_BOOKINGS_NODUP
  UNION ALL
  SELECT 3, 'booking_key repeated (must be 0)', COUNT(*) - COUNT(DISTINCT booking_key), 0
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 4, 'Rows flagged as duplicate copies', COUNT_IF(is_duplicate_row = 1), 31994
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 5, 'Rows with no arrival_date', COUNT_IF(arrival_date IS NULL), 0
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 6, 'Rows with no reservation_status_date', COUNT_IF(reservation_status_date IS NULL), 0
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 7, 'Rows with no is_canceled', COUNT_IF(is_canceled IS NULL), 0
  FROM CLEAN_BOOKINGS
) checks
ORDER BY check_no;

-- 5B. MISSING VALUES CONVERTED (6 checks)
-- Did the words NULL and NA become real empty values? The counts of empty values must equal the counts found in the audit.
SELECT check_no, check_name, found, expected,
       CASE WHEN ABS(found - expected) < 0.005 THEN 'MATCH' ELSE 'DIFFERENT' END AS result
FROM (
  SELECT 8 AS check_no, 'The word NULL left in agent_id, company_id or country_code (must be 0)' AS check_name, COUNT_IF(agent_id = 'NULL' OR company_id = 'NULL' OR country_code = 'NULL') AS found, 0 AS expected
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 9, 'Rows with agent_id empty', COUNT_IF(agent_id IS NULL), 16340
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 10, 'Rows with company_id empty', COUNT_IF(company_id IS NULL), 112593
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 11, 'Rows with country_code empty', COUNT_IF(country_code IS NULL), 488
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 12, 'Rows with country_name = Unknown', COUNT_IF(country_name = 'Unknown'), 488
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 13, 'Rows with children empty', COUNT_IF(children IS NULL), 4
  FROM CLEAN_BOOKINGS
) checks
ORDER BY check_no;

-- 5C. PRICE FLAGS AND DATA QUALITY FLAGS (8 checks)
-- Are the strange prices and the other problems flagged in the right number of rows?
SELECT check_no, check_name, found, expected,
       CASE WHEN ABS(found - expected) < 0.005 THEN 'MATCH' ELSE 'DIFFERENT' END AS result
FROM (
  SELECT 14 AS check_no, 'Rows with adr_clean empty (1 negative + 1 above 1,000)' AS check_name, COUNT_IF(adr_clean IS NULL) AS found, 2 AS expected
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 15, 'adr_flag = NEGATIVE', COUNT_IF(adr_flag = 'NEGATIVE'), 1
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 16, 'adr_flag = EXTREME', COUNT_IF(adr_flag = 'EXTREME'), 1
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 17, 'adr_flag = ZERO', COUNT_IF(adr_flag = 'ZERO'), 1959
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 18, 'dq_flags contains DUPLICATE', COUNT_IF(dq_flags LIKE '%DUPLICATE%'), 31994
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 19, 'dq_flags contains ZERO_NIGHTS', COUNT_IF(dq_flags LIKE '%ZERO_NIGHTS%'), 715
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 20, 'dq_flags contains ZERO_ADULTS', COUNT_IF(dq_flags LIKE '%ZERO_ADULTS%'), 403
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 21, 'dq_flags contains ZERO_GUESTS', COUNT_IF(dq_flags LIKE '%ZERO_GUESTS%'), 180
  FROM CLEAN_BOOKINGS
) checks
ORDER BY check_no;

-- 5D. THE MAIN NUMBERS STILL AGREE (8 checks)
-- Cleaning must not change the story: cancellations, revenue estimate and the joins must agree with the audit.
SELECT check_no, check_name, found, expected,
       CASE WHEN ABS(found - expected) < 0.005 THEN 'MATCH' ELSE 'DIFFERENT' END AS result
FROM (
  SELECT 22 AS check_no, 'Cancelled bookings' AS check_name, COUNT_IF(is_canceled = 1) AS found, 44224 AS expected
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 23, 'Cancellation rate %, both hotels', ROUND(AVG(is_canceled) * 100, 2), 37.04
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 24, 'Cancellation rate %, resort hotel', ROUND(AVG(is_canceled) * 100, 2), 27.76
  FROM CLEAN_BOOKINGS WHERE source_file = 'RESORT'
  UNION ALL
  SELECT 25, 'Cancellation rate %, city hotel', ROUND(AVG(is_canceled) * 100, 2), 41.73
  FROM CLEAN_BOOKINGS WHERE source_file = 'CITY'
  UNION ALL
  SELECT 26, 'Revenue estimate, all bookings (sum)', ROUND(SUM(revenue_estimate), 2), 42718161.33
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 27, 'Revenue estimate, cancelled bookings (sum)', ROUND(SUM(CASE WHEN is_canceled = 1 THEN revenue_estimate END), 2), 16721837.12
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 28, 'Rows with no arrival_weekday (the calendar join worked if 0)', COUNT_IF(arrival_weekday IS NULL), 0
  FROM CLEAN_BOOKINGS
  UNION ALL
  SELECT 29, 'Rows with continent = Unknown', COUNT_IF(continent = 'Unknown'), 488
  FROM CLEAN_BOOKINGS
) checks
ORDER BY check_no;

/* ==========================================================================
   STEP 6: CLEANING LOG (every rule and how many rows it changed)
   ========================================================================== */

-- 6A. Rules R1 to R5: missing words, types, dates, prices and strange bookings
SELECT 'R1' AS rule_id, 'agent' AS column_name, 'The word NULL' AS issue, 'Replaced by a real empty value (agent_id)' AS rule_applied, COUNT_IF(agent_id IS NULL) AS rows_affected, 'Applied' AS decision FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R1', 'company', 'The word NULL', 'Replaced by a real empty value (company_id)', COUNT_IF(company_id IS NULL), 'Applied' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R1', 'country', 'The word NULL', 'Replaced by a real empty value (country_code), country_name = Unknown', COUNT_IF(country_code IS NULL), 'Applied' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R1', 'children', 'The word NA', 'Replaced by a real empty value, counted as 0 in total_guests', COUNT_IF(children IS NULL), 'Applied' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R2', '17 numeric columns and 1 date column', 'Numbers and dates stored as text', 'Converted with TRY_CAST', COUNT(*), 'Applied to every row' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R3', 'arrival_date', 'No single arrival date in the source', 'Built from year + month name + day', COUNT_IF(arrival_date IS NOT NULL), 'Applied' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R4', 'adr', 'Negative price', 'adr_clean = empty, adr_flag = NEGATIVE', COUNT_IF(adr_flag = 'NEGATIVE'), 'Applied' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R4', 'adr', 'Extreme price (above 1000)', 'adr_clean = empty, adr_flag = EXTREME', COUNT_IF(adr_flag = 'EXTREME'), 'Applied' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R4', 'adr', 'Zero price', 'Kept, adr_flag = ZERO', COUNT_IF(adr_flag = 'ZERO'), 'Kept and flagged' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R5', 'adults', 'Zero adults', 'Kept, dq_flags = ZERO_ADULTS', COUNT_IF(adults = 0), 'Kept and flagged' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R5', 'adults + children + babies', 'Zero guests', 'Kept, dq_flags = ZERO_GUESTS', COUNT_IF(total_guests = 0), 'Kept and flagged' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R5', 'stays', 'Zero nights', 'Kept, dq_flags = ZERO_NIGHTS', COUNT_IF(total_nights = 0), 'Kept and flagged' FROM CLEAN_BOOKINGS
;

-- 6B. Rules R6 to R10: duplicates, categories, helper columns, key, joins and revenue
SELECT 'R6' AS rule_id, 'all 32 columns' AS column_name, 'Exact duplicate rows' AS issue, 'Flagged in is_duplicate_row. The view CLEAN_BOOKINGS_NODUP keeps one copy' AS rule_applied, COUNT_IF(is_duplicate_row = 1) AS rows_affected, 'Flagged, NOT deleted [OWNER DECISION]' AS decision FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R7', 'meal, market_segment, distribution_channel', 'The value Undefined', 'Kept as a category', COUNT_IF(meal = 'Undefined' OR market_segment = 'Undefined' OR distribution_channel = 'Undefined'), 'Kept' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R7', 'helper columns', 'Useful measures missing', 'Added total_nights, total_guests, lead_time_band, room_type_changed, has_agent, has_company', COUNT(*), 'Applied to every row' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R8', 'booking_key', 'No booking ID in the source', 'Created from the source file and the row number', COUNT(DISTINCT booking_key), 'Applied' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R9', 'country_name, continent', 'Only a country code in the source', 'Joined from the country table', COUNT_IF(country_name <> 'Unknown'), 'Applied' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R9', 'arrival_weekday, arrival_season', 'No weekday or season in the source', 'Joined from the calendar', COUNT_IF(arrival_weekday IS NOT NULL), 'Applied' FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'R10', 'revenue_estimate', 'No revenue column in the source', 'adr_clean x total_nights (an estimate)', COUNT_IF(revenue_estimate IS NOT NULL), 'Applied' FROM CLEAN_BOOKINGS
;

/* ==========================================================================
   STEP 7: SUMMARY QUERIES FOR YOUR REPORT
   Copy the results into your report or take screenshots.
   ========================================================================== */

-- 7a. Before and after: rows in the raw data and in the clean tables
SELECT 'RAW (both hotels)' AS layer, COUNT(*) AS row_count FROM C_BOOKINGS_TEXT
UNION ALL SELECT 'CLEAN_BOOKINGS (all rows)', COUNT(*) FROM CLEAN_BOOKINGS
UNION ALL SELECT 'CLEAN_BOOKINGS_NODUP (no duplicate copies)', COUNT(*) FROM CLEAN_BOOKINGS_NODUP;

-- 7b. Which data quality flags exist, and how many rows carry each one
SELECT COALESCE(dq_flags, 'NO FLAG') AS dq_flags, COUNT(*) AS row_count
FROM CLEAN_BOOKINGS GROUP BY COALESCE(dq_flags, 'NO FLAG') ORDER BY row_count DESC;

-- 7c. First result on clean data: cancellation rate by lead time band
SELECT lead_time_band, COUNT(*) AS bookings, ROUND(AVG(is_canceled) * 100, 1) AS cancel_rate_pct
FROM CLEAN_BOOKINGS GROUP BY lead_time_band ORDER BY MIN(lead_time);

-- 7d. Why the duplicate decision matters: cancellation rate by hotel, with and without duplicate copies
SELECT 'with duplicates' AS version, hotel, COUNT(*) AS bookings, ROUND(AVG(is_canceled) * 100, 1) AS cancel_rate_pct FROM CLEAN_BOOKINGS GROUP BY hotel
UNION ALL
SELECT 'without duplicates', hotel, COUNT(*), ROUND(AVG(is_canceled) * 100, 1) FROM CLEAN_BOOKINGS_NODUP GROUP BY hotel
ORDER BY 1, 2;

-- 7e. Same comparison by deposit type
SELECT 'with duplicates' AS version, deposit_type, COUNT(*) AS bookings, ROUND(AVG(is_canceled) * 100, 1) AS cancel_rate_pct FROM CLEAN_BOOKINGS GROUP BY deposit_type
UNION ALL
SELECT 'without duplicates', deposit_type, COUNT(*), ROUND(AVG(is_canceled) * 100, 1) FROM CLEAN_BOOKINGS_NODUP GROUP BY deposit_type
ORDER BY 1, 2;

-- 7f. Overall cancellation rate, with and without duplicate copies
SELECT 'with duplicates' AS version, COUNT(*) AS bookings, ROUND(AVG(is_canceled) * 100, 1) AS cancel_rate_pct FROM CLEAN_BOOKINGS
UNION ALL
SELECT 'without duplicates', COUNT(*), ROUND(AVG(is_canceled) * 100, 1) FROM CLEAN_BOOKINGS_NODUP;

/* END OF CLEANING. Use CLEAN_BOOKINGS (or CLEAN_BOOKINGS_NODUP) for SQL analysis, Python and Power BI. */


