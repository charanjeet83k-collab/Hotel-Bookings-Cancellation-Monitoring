/* ==========================================================================
   PROJECT 2 - HOTEL BOOKING CANCELLATION MONITORING
   DATA AUDIT IN SNOWFLAKE   (database: HOTEL_AUDIT_DB)

   This file only READS your data. It does not insert, load, change or delete any data.
   You upload the 4 files yourself (instructions below), then run this file.

   The file has 4 steps. Run them one at a time (select the lines, press Run):
     STEP 1  Settings: which database and schema to use
     STEP 2  Look at your tables: row counts and column types
     STEP 3  Prepare the audit: creates 3 small TEMPORARY views (helpers)
     STEP 4  The audit, in 6 small parts (4A to 4F). Each part is one short query.

   About the 3 temporary views (V_BOOKINGS, V_CALENDAR, V_COUNTRY):
     They only make the audit queries short and easy to read. They hold no copy of your data,
     they change nothing, and they disappear when you close the worksheet.

   HOW TO READ THE RESULT OF EACH PART (4A to 4F)
     found       = what Snowflake finds in YOUR uploaded data
     expected    = what the audit of the source files found
     result      = MATCH if found = expected, otherwise DIFFERENT
     how_serious = None (nothing found), Info, Low, Medium or High
     what_cleaning_does = what the cleaning step will do about it later
   If any result says DIFFERENT, your uploaded data is not the same as the source: check your upload.
   Copy the result of each part into your audit report (one small table per part).

   --------------------------------------------------------------------------
   HOW TO UPLOAD THE 4 FILES (Snowsight, no SQL needed)
     1. Left menu: Data > Add Data > Load data into a Snowflake table
     2. Select the file, then choose database HOTEL_AUDIT_DB and schema PUBLIC
     3. Choose "Create new table" and type the table name from the list below
     4. File format: CSV, "first line contains the header"
     5. Repeat for each file:
          Resort_Hotel_H1.csv  -> table RESORT_HOTEL_H1
          City_Hotel_H2.csv    -> table CITY_HOTEL_H2
          country_lookup.csv   -> table COUNTRY_LOOKUP
          calendar.csv         -> table CALENDAR
     Snowflake may choose number or date types for some columns. This file works with any of them.
     If your table names are different, use Find and Replace (Ctrl+H) in the worksheet to change
     the 4 names above wherever they appear in this file.
   ========================================================================== */

/* ==========================================================================
   STEP 1: SETTINGS
   ========================================================================== */

USE DATABASE HOTEL_AUDIT_DB;
USE SCHEMA PUBLIC;                 

/* ==========================================================================
   STEP 2: LOOK AT YOUR TABLES
   ========================================================================== */

-- 2a. Row count of each table. Expected: 40,060 / 79,330 / 178 / 1,096
SELECT 'RESORT' AS table_name, COUNT(*) AS row_count, 40060 AS expected FROM RESORT_HOTEL_H1
UNION ALL SELECT 'CITY', COUNT(*), 79330 FROM CITY_HOTEL_H2
UNION ALL SELECT 'COUNTRY LOOKUP', COUNT(*), 178 FROM COUNTRY_LOOKUP
UNION ALL SELECT 'CALENDAR', COUNT(*), 1096 FROM CALENDAR;

-- 2b. Every column with the data type. Expected column counts: 32 / 32 / 3 / 9
SELECT table_name, ordinal_position, column_name, data_type
FROM INFORMATION_SCHEMA.COLUMNS
WHERE UPPER(table_schema) = UPPER(CURRENT_SCHEMA())
  AND UPPER(table_name) IN ('RESORT_HOTEL_H1', 'CITY_HOTEL_H2', 'COUNTRY_LOOKUP', 'CALENDAR')
ORDER BY table_name, ordinal_position;

/* ==========================================================================
   STEP 3: PREPARE THE AUDIT (run all 3 statements, once)
   ========================================================================== */

-- 3a. V_BOOKINGS = both hotels in one list. Every column is turned into text, so the checks
--     give the same answer whatever type Snowflake chose. Two helper columns are added at the end:
--     arrival_month_no (month name as a number) and arrival_date_text (year-month-day as text).
CREATE OR REPLACE TEMPORARY VIEW V_BOOKINGS AS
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
       CASE arrival_date_month WHEN 'January' THEN 1 WHEN 'February' THEN 2 WHEN 'March' THEN 3 WHEN 'April' THEN 4 WHEN 'May' THEN 5 WHEN 'June' THEN 6 WHEN 'July' THEN 7 WHEN 'August' THEN 8 WHEN 'September' THEN 9 WHEN 'October' THEN 10 WHEN 'November' THEN 11 WHEN 'December' THEN 12 END AS arrival_month_no,
       arrival_date_year || '-' || LPAD(CAST(CASE arrival_date_month WHEN 'January' THEN 1 WHEN 'February' THEN 2 WHEN 'March' THEN 3 WHEN 'April' THEN 4 WHEN 'May' THEN 5 WHEN 'June' THEN 6 WHEN 'July' THEN 7 WHEN 'August' THEN 8 WHEN 'September' THEN 9 WHEN 'October' THEN 10 WHEN 'November' THEN 11 WHEN 'December' THEN 12 END AS VARCHAR), 2, '0') || '-' || LPAD(arrival_date_day_of_month, 2, '0') AS arrival_date_text
FROM both_hotels;

-- 3b. V_CALENDAR = the calendar dates as text
CREATE OR REPLACE TEMPORARY VIEW V_CALENDAR AS
SELECT COALESCE(CAST(date AS VARCHAR), 'NULL') AS calendar_date FROM CALENDAR;

-- 3c. V_COUNTRY = the country codes as text
CREATE OR REPLACE TEMPORARY VIEW V_COUNTRY AS
SELECT COALESCE(CAST(c1 AS VARCHAR), 'NULL') AS country_code FROM COUNTRY_LOOKUP;

-- 3d. INITIAL DATA PROFILING
-- Check missing values in hotel booking columns
-- INITIAL DATA PROFILING
-- Identify missing values and Undefined categories

SELECT
    COUNT(*) AS TOTAL_BOOKINGS,

    -- Missing Values
    COALESCE(COUNT_IF(
        AGENT IS NULL
        OR UPPER(TRIM(AGENT::VARCHAR)) IN ('NULL', '')
    ), 0) AS MISSING_AGENT,

    COALESCE(COUNT_IF(
        COMPANY IS NULL
        OR UPPER(TRIM(COMPANY::VARCHAR)) IN ('NULL', '')
    ), 0) AS MISSING_COMPANY,

    COALESCE(COUNT_IF(
        COUNTRY IS NULL
        OR UPPER(TRIM(COUNTRY::VARCHAR)) IN ('NULL', '')
    ), 0) AS MISSING_COUNTRY,

    COALESCE(COUNT_IF(
        CHILDREN IS NULL
        OR UPPER(TRIM(CHILDREN::VARCHAR)) IN ('NA', '')
    ), 0) AS MISSING_CHILDREN,

    -- Undefined Categories
    COALESCE(COUNT_IF(
        UPPER(TRIM(MEAL::VARCHAR)) = 'UNDEFINED'
    ), 0) AS UNDEFINED_MEAL,

    COALESCE(COUNT_IF(
        UPPER(TRIM(MARKET_SEGMENT::VARCHAR)) = 'UNDEFINED'
    ), 0) AS UNDEFINED_MARKET_SEGMENT,

    COALESCE(COUNT_IF(
        UPPER(TRIM(DISTRIBUTION_CHANNEL::VARCHAR)) = 'UNDEFINED'
    ), 0) AS UNDEFINED_DISTRIBUTION_CHANNEL

FROM V_BOOKINGS;

/* ==========================================================================
   STEP 4: THE AUDIT, IN 6 SMALL PARTS
   Run each part on its own: click inside the query and press Run.
   ========================================================================== */


-- 4A. THE SIZE OF YOUR TABLES (7 checks)
-- Did all the rows and columns arrive? These numbers must match the source files.
SELECT check_no,check_name,found,expected,
CASE WHEN found = expected THEN 'MATCH'ELSE 'DIFFERENT'END AS result,
CASE WHEN found = expected THEN 'Info'ELSE 'High'END AS how_serious,what_cleaning_does
FROM (
SELECT 1 AS check_no,'Rows in the resort table' AS check_name,COUNT(*) AS found,40060 AS expected,'Nothing. Must match the source file' AS what_cleaning_does FROM RESORT_HOTEL_H1
    UNION ALL
SELECT 2,'Rows in the city table',COUNT(*),79330,'Nothing. Must match the source file'FROM CITY_HOTEL_H2
    UNION ALL
SELECT 3,'Rows in both hotel tables together',COUNT(*),119390,'Nothing. Must match the source files'FROM V_BOOKINGS
    UNION ALL
SELECT 4,'Columns in the resort table',COUNT(*),32, 'Nothing'FROM INFORMATION_SCHEMA.COLUMNS WHERE UPPER(TABLE_SCHEMA) = UPPER(CURRENT_SCHEMA())AND UPPER(TABLE_NAME) = 'RESORT_HOTEL_H1'
    UNION ALL
SELECT 5,'Columns in the city table',COUNT(*),32,'Nothing'FROM INFORMATION_SCHEMA.COLUMNS WHERE UPPER(TABLE_SCHEMA) =   UPPER(CURRENT_SCHEMA())AND UPPER(TABLE_NAME) = 'CITY_HOTEL_H2'
    UNION ALL
SELECT 6,'Rows in the country lookup table',COUNT(*),178,'Remove the extra header row during cleaning. Keep original table   unchanged.'FROM COUNTRY_LOOKUP
    UNION ALL
SELECT 7,'Rows in the calendar table',COUNT(*),1096,'Nothing'FROM CALENDAR
) checks
ORDER BY check_no;

-- 4B. MISSING VALUES (8 checks)
-- Where is data missing? In this dataset the word NULL means missing. Having some is normal, but cleaning must turn the word NULL into a real empty value.
SELECT check_no, check_name, found, expected,
       CASE WHEN found = expected THEN 'MATCH' ELSE 'DIFFERENT' END AS result,
       CASE WHEN found <> expected OR found IS NULL THEN 'High'
        WHEN level = 'Info' THEN 'Info'
        WHEN found = 0 THEN 'None'
        ELSE level
    END AS how_serious,what_cleaning_does
FROM (
  SELECT 8 AS check_no, 'agent: rows with the word NULL' AS check_name, COUNT_IF(agent = 'NULL') AS found, 16340 AS expected, 'Low' AS level, 'Make it a real empty value, add a has_agent flag' AS what_cleaning_does
  FROM V_BOOKINGS
  UNION ALL
SELECT 9, 'company: rows with the word NULL (94% empty)', COUNT_IF(company = 'NULL'), 112593, 'Low', 'Make it a real empty value, add a has_company flag'
  FROM V_BOOKINGS
  UNION ALL
SELECT 10, 'country: rows with the word NULL', COUNT_IF(country = 'NULL'), 488, 'Low', 'Make it a real empty value, country name shows Unknown'FROM V_BOOKINGS
  UNION ALL
SELECT 11, 'children: rows with the word NA', COUNT_IF(children = 'NA'), 4, 'Low', 'Make it a real empty value, count it as 0 children in totals'FROM V_BOOKINGS
  UNION ALL
SELECT 12, 'Completely empty cells in 8 key columns', COUNT_IF(hotel = '' OR is_canceled = '' OR lead_time = '' OR adr = '' OR country = '' OR deposit_type = '' OR reservation_status = '' OR reservation_status_date = ''), 0, 'High', 'Nothing needed if 0'
  FROM V_BOOKINGS
  UNION ALL
SELECT 13, 'meal: rows with the value Undefined', COUNT_IF(meal = 'Undefined'), 1169, 'Low', 'Keep it as its own category'
  FROM V_BOOKINGS
  UNION ALL
SELECT 14, 'market_segment: rows with the value Undefined', COUNT_IF(market_segment = 'Undefined'), 2, 'Low', 'Keep it as its own category'
  FROM V_BOOKINGS
  UNION ALL
SELECT 15, 'distribution_channel: rows with the value Undefined', COUNT_IF(distribution_channel = 'Undefined'), 5, 'Low', 'Keep it as its own category'
  FROM V_BOOKINGS
) checks
ORDER BY check_no;

-- 4C. DUPLICATE ROWS (1 check)
-- Are some rows exact copies of other rows? The data has no booking ID, so we cannot be sure they are mistakes. If you remove them, 119,390 - 31,994 = 87,396 rows remain.
SELECT
    check_no,
    check_name,
    found,
    expected,

    CASE
        WHEN found = expected THEN 'MATCH'
        ELSE 'DIFFERENT'
    END AS result,

    CASE
        WHEN found = 0 THEN 'None'
        ELSE level
    END AS how_serious,

    what_cleaning_does

FROM (
    SELECT
        16 AS check_no,
        'Exact duplicate rows (all 32 columns equal)' AS check_name,

        (SELECT COUNT(*) FROM V_BOOKINGS)
        -
        (SELECT COUNT(*)
         FROM (SELECT DISTINCT * FROM V_BOOKINGS) d) AS found,

        31994 AS expected,
        'High' AS level,

        'Flag them, do not delete. OWNER DECISION: cancel rates change a lot with or without them'
        AS what_cleaning_does

    FROM (SELECT 1) one
) checks

ORDER BY check_no;

-- 4D. VALUES THAT LOOK WRONG OR STRANGE (9 checks)
-- Are there impossible or unusual numbers? A problem is only a problem when found is more than 0 (but see the expected column).
SELECT check_no, check_name, found, expected,
       CASE WHEN found = expected THEN 'MATCH'ELSE 'DIFFERENT'
END AS result,
       CASE WHEN level = 'Info' THEN 'Info' WHEN found = 0 THEN 'None' ELSE level END AS how_serious,
       what_cleaning_does
FROM (
  SELECT 17 AS check_no, 'is_canceled is not 0 or 1' AS check_name, COUNT_IF(is_canceled NOT IN ('0','1')) AS found, 0 AS expected, 'High' AS level, 'Nothing needed if 0' AS what_cleaning_does
  FROM V_BOOKINGS
  UNION ALL
  SELECT 18, 'lead_time is negative', COUNT_IF(TRY_CAST(lead_time AS INTEGER) < 0), 0, 'High', 'Nothing needed if 0'
  FROM V_BOOKINGS
  UNION ALL
  SELECT 19, 'lead_time is more than 365 days', COUNT_IF(TRY_CAST(lead_time AS INTEGER) > 365), 3148, 'Info', 'Valid values. Keep them (band 366+)'
  FROM V_BOOKINGS
  UNION ALL
  SELECT 20, 'adr (price per night) is negative', COUNT_IF(TRY_CAST(adr AS DECIMAL(10,2)) < 0), 1, 'High', 'adr_clean = empty, adr_flag = NEGATIVE'
  FROM V_BOOKINGS
  UNION ALL
  SELECT 21, 'adr (price per night) is zero', COUNT_IF(TRY_CAST(adr AS DECIMAL(10,2)) = 0), 1959, 'Medium', 'Keep (may be free stays), adr_flag = ZERO'
  FROM V_BOOKINGS
  UNION ALL
  SELECT 22, 'adr (price per night) is above 1000', COUNT_IF(TRY_CAST(adr AS DECIMAL(10,2)) > 1000), 1, 'High', 'adr_clean = empty, adr_flag = EXTREME'
  FROM V_BOOKINGS
  UNION ALL
  SELECT 23, 'Bookings with 0 adults', COUNT_IF(TRY_CAST(adults AS INTEGER) = 0), 403, 'Medium', 'Keep, flag ZERO_ADULTS'
  FROM V_BOOKINGS
  UNION ALL
  SELECT 24, 'Bookings with 0 guests in total', COUNT_IF(TRY_CAST(adults AS INTEGER) = 0 AND COALESCE(TRY_CAST(children AS INTEGER), 0) = 0 AND TRY_CAST(babies AS INTEGER) = 0), 180, 'Medium', 'Keep, flag ZERO_GUESTS'
  FROM V_BOOKINGS
  UNION ALL
  SELECT 25, 'Bookings with 0 nights', COUNT_IF(TRY_CAST(stays_in_weekend_nights AS INTEGER) + TRY_CAST(stays_in_week_nights AS INTEGER) = 0), 715, 'Medium', 'Keep, flag ZERO_NIGHTS, revenue estimate = 0'
  FROM V_BOOKINGS
) checks
ORDER BY check_no;

-- 4E. DATES, LINKS BETWEEN TABLES AND CONSISTENCY (7 checks)
-- Do the tables link properly, and does the data agree with itself? The first six should find 0 problems.
SELECT check_no, check_name, found, expected,
       CASE WHEN found = expected THEN 'MATCH'
    ELSE 'DIFFERENT'
END AS result,
       CASE WHEN level = 'Info' THEN 'Info' WHEN found = 0 THEN 'None' ELSE level END AS how_serious,
       what_cleaning_does
FROM (
  SELECT 26 AS check_no, 'Month name not recognised' AS check_name, COUNT_IF(arrival_month_no IS NULL) AS found, 0 AS expected, 'High' AS level, 'Nothing needed if 0' AS what_cleaning_does
  FROM V_BOOKINGS
  UNION ALL
  SELECT 27, 'Arrival date missing from the calendar table', COUNT_IF(c.calendar_date IS NULL), 0, 'High', 'Nothing needed if 0'
  FROM V_BOOKINGS b LEFT JOIN V_CALENDAR c ON c.calendar_date = b.arrival_date_text
  UNION ALL
  SELECT 28, 'Status date missing from the calendar table', COUNT_IF(c.calendar_date IS NULL), 0, 'High', 'Nothing needed if 0'
  FROM V_BOOKINGS b LEFT JOIN V_CALENDAR c ON c.calendar_date = b.reservation_status_date
  UNION ALL
  SELECT 29, 'Country code missing from the lookup table', COUNT_IF(l.country_code IS NULL), 0, 'High', 'Nothing needed if 0'
  FROM V_BOOKINGS b LEFT JOIN V_COUNTRY l ON l.country_code = b.country
  UNION ALL
  SELECT 30, 'is_canceled disagrees with reservation_status', COUNT_IF((is_canceled = '1' AND reservation_status = 'Check-Out') OR (is_canceled = '0' AND reservation_status <> 'Check-Out')), 0, 'High', 'Nothing needed if 0'
  FROM V_BOOKINGS
  UNION ALL
  SELECT 31, 'Cells that should be numbers but are not (17 columns)', COUNT_IF(TRY_CAST(lead_time AS DECIMAL(10,2)) IS NULL) + COUNT_IF(TRY_CAST(arrival_date_year AS DECIMAL(10,2)) IS NULL) + COUNT_IF(TRY_CAST(arrival_date_week_number AS DECIMAL(10,2)) IS NULL)
           + COUNT_IF(TRY_CAST(arrival_date_day_of_month AS DECIMAL(10,2)) IS NULL) + COUNT_IF(TRY_CAST(stays_in_weekend_nights AS DECIMAL(10,2)) IS NULL) + COUNT_IF(TRY_CAST(stays_in_week_nights AS DECIMAL(10,2)) IS NULL)
           + COUNT_IF(TRY_CAST(adults AS DECIMAL(10,2)) IS NULL) + COUNT_IF(TRY_CAST(babies AS DECIMAL(10,2)) IS NULL) + COUNT_IF(TRY_CAST(is_repeated_guest AS DECIMAL(10,2)) IS NULL)
           + COUNT_IF(TRY_CAST(previous_cancellations AS DECIMAL(10,2)) IS NULL) + COUNT_IF(TRY_CAST(previous_bookings_not_canceled AS DECIMAL(10,2)) IS NULL) + COUNT_IF(TRY_CAST(booking_changes AS DECIMAL(10,2)) IS NULL)
           + COUNT_IF(TRY_CAST(days_in_waiting_list AS DECIMAL(10,2)) IS NULL) + COUNT_IF(TRY_CAST(adr AS DECIMAL(10,2)) IS NULL) + COUNT_IF(TRY_CAST(required_car_parking_spaces AS DECIMAL(10,2)) IS NULL)
           + COUNT_IF(TRY_CAST(total_of_special_requests AS DECIMAL(10,2)) IS NULL) + COUNT_IF(TRY_CAST(is_canceled AS DECIMAL(10,2)) IS NULL), 0, 'High', 'Nothing needed if 0 (children is checked in 4B)'
  FROM V_BOOKINGS
  UNION ALL
  SELECT 32, 'Room given differs from room booked', COUNT_IF(reserved_room_type <> assigned_room_type), 14917, 'Info', 'Keep, room_type_changed = 1'
  FROM V_BOOKINGS
) checks
ORDER BY check_no;

-- 4F. SANITY CHECK: THE HEADLINE NUMBERS (4 checks)
-- Do the main cancellation numbers agree with what we saw in the source files?

SELECT check_no,check_name,found,expected,
   CASE WHEN check_no = 33 AND found = expected THEN 'MATCH'
    WHEN check_no IN (34, 35, 36)AND ABS(found - expected) < 0.005 THEN 'MATCH'ELSE 'DIFFERENT'
END AS result,
    CASE WHEN found IS NULL THEN 'High'
         WHEN found = expected THEN 'Info'
         WHEN check_no IN (34, 35, 36) AND ABS(found - expected) < 0.005 THEN 'Info'ELSE 'High'
END AS how_serious,what_cleaning_does
FROM (
      SELECT 33 AS check_no,'Cancelled bookings (count)' AS check_name,
      COALESCE(COUNT_IF(is_canceled = '1'), 0) AS found,44224 AS expected,'Info' AS level,'Nothing' AS what_cleaning_does
      FROM V_BOOKINGS
      UNION ALL
      SELECT 34, 'Cancellation rate %, both hotels',ROUND(AVG(CAST(is_canceled AS FLOAT)) * 100, 2),37.04,'Info','Nothing'
      FROM V_BOOKINGS
      UNION ALL
      SELECT 35,'Cancellation rate %, resort hotel',ROUND(AVG(CAST(is_canceled AS FLOAT)) * 100, 2), 27.76,'Info','Nothing'
      FROM V_BOOKINGS
      WHERE source_file = 'RESORT'
      UNION ALL
      SELECT 36,'Cancellation rate %, city hotel',ROUND(AVG(CAST(is_canceled AS FLOAT)) * 100, 2),41.73,'Info','Nothing'
      FROM V_BOOKINGS
      WHERE source_file = 'CITY'
) checks
ORDER BY check_no;


/* END OF AUDIT. When all 6 parts are done, you have 36 checks. Next file: data cleaning. */

