-- =============================================================================
-- PesaPap growth analytics: SQL queries (SQLite)
-- PLP Academy · Data Analytics with Python · Week 5 assignment
--
-- Tables (built from the generator CSVs by pesapap_analysis.ipynb):
--   users(user_id PK, signup_date, county, acquisition_channel)
--   transactions(txn_id PK, user_id FK -> users.user_id, txn_date, product, amount)
--   experiment(user_id PK/FK -> users.user_id, "group", converted)
--
-- Each block starts with "-- name: <id>" so the notebook can run every query
-- exactly as written here. Dates are stored as ISO text (YYYY-MM-DD), so text
-- comparison and strftime() both work.
-- =============================================================================


-- name: schema
-- Setup: create the three tables with their primary and foreign keys before
-- loading the CSVs, so SQLite enforces one row per key and valid user links.
DROP VIEW IF EXISTS valid_transactions;
DROP TABLE IF EXISTS experiment;
DROP TABLE IF EXISTS transactions;
DROP TABLE IF EXISTS users;
CREATE TABLE users (
    user_id             INTEGER PRIMARY KEY,
    signup_date         TEXT    NOT NULL,          -- YYYY-MM-DD
    county              TEXT    NOT NULL,
    acquisition_channel TEXT    NOT NULL
);
CREATE TABLE transactions (
    txn_id   INTEGER PRIMARY KEY,
    user_id  INTEGER NOT NULL REFERENCES users (user_id),
    txn_date TEXT    NOT NULL,                     -- YYYY-MM-DD
    product  TEXT    NOT NULL,
    amount   REAL    NOT NULL                      -- KES
);
CREATE TABLE experiment (
    user_id   INTEGER PRIMARY KEY REFERENCES users (user_id),
    "group"   TEXT    NOT NULL CHECK ("group" IN ('A', 'B')),
    converted INTEGER NOT NULL CHECK (converted IN (0, 1))
);


-- name: integrity_checks
-- Business question: Is the raw data structurally sound? (row counts, unique
-- keys, no missing values, every user_id links to a real user, positive amounts)
SELECT 'users: rows' AS check_name, COUNT(*) AS result FROM users
UNION ALL
SELECT 'users: duplicate user_id', COUNT(*) - COUNT(DISTINCT user_id) FROM users
UNION ALL
SELECT 'users: rows with a missing value',
       SUM(CASE WHEN signup_date IS NULL OR county IS NULL
                  OR acquisition_channel IS NULL THEN 1 ELSE 0 END)
FROM users
UNION ALL
SELECT 'transactions: rows', COUNT(*) FROM transactions
UNION ALL
SELECT 'transactions: duplicate txn_id', COUNT(*) - COUNT(DISTINCT txn_id) FROM transactions
UNION ALL
SELECT 'transactions: rows with a missing value',
       SUM(CASE WHEN user_id IS NULL OR txn_date IS NULL OR product IS NULL
                  OR amount IS NULL THEN 1 ELSE 0 END)
FROM transactions
UNION ALL
SELECT 'transactions: user_id not found in users', COUNT(*)
FROM transactions AS t
LEFT JOIN users AS u ON u.user_id = t.user_id
WHERE u.user_id IS NULL
UNION ALL
SELECT 'transactions: amount <= 0', SUM(CASE WHEN amount <= 0 THEN 1 ELSE 0 END)
FROM transactions
UNION ALL
SELECT 'experiment: rows', COUNT(*) FROM experiment
UNION ALL
SELECT 'experiment: user_id not found in users', COUNT(*)
FROM experiment AS e
LEFT JOIN users AS u ON u.user_id = e.user_id
WHERE u.user_id IS NULL;


-- name: date_ranges
-- Business question: What period does each date column cover? If transactions
-- start before the last sign-ups, some transactions could predate their user.
SELECT 'users.signup_date' AS date_column,
       MIN(signup_date)    AS earliest,
       MAX(signup_date)    AS latest
FROM users
UNION ALL
SELECT 'transactions.txn_date', MIN(txn_date), MAX(txn_date)
FROM transactions;


-- name: validation
-- Business question: Can we trust the transaction dates? How many transactions
-- are dated BEFORE the user signed up (impossible), how much value do they carry,
-- and how many users are affected?
SELECT
    COUNT(*)                                                        AS total_txns,
    SUM(CASE WHEN t.txn_date < u.signup_date THEN 1 ELSE 0 END)     AS txns_before_signup,
    ROUND(100.0 * SUM(CASE WHEN t.txn_date < u.signup_date THEN 1 ELSE 0 END)
          / COUNT(*), 1)                                            AS pct_txns_before_signup,
    ROUND(SUM(CASE WHEN t.txn_date < u.signup_date THEN t.amount ELSE 0 END), 0)
                                                                    AS value_before_signup,
    ROUND(100.0 * SUM(CASE WHEN t.txn_date < u.signup_date THEN t.amount ELSE 0 END)
          / SUM(t.amount), 1)                                       AS pct_value_before_signup,
    COUNT(DISTINCT CASE WHEN t.txn_date < u.signup_date THEN t.user_id END)
                                                                    AS users_affected
FROM transactions AS t
JOIN users AS u
  ON u.user_id = t.user_id;


-- name: validation_gap
-- Business question: How far before signup are the impossible transactions
-- dated? (If most were only a day early, a time-zone slip could explain them.)
WITH early AS (
    SELECT julianday(u.signup_date) - julianday(t.txn_date) AS days_early
    FROM transactions AS t
    JOIN users AS u
      ON u.user_id = t.user_id
    WHERE t.txn_date < u.signup_date
)
SELECT
    CASE
        WHEN days_early <= 1  THEN '1 day'
        WHEN days_early <= 7  THEN '2-7 days'
        WHEN days_early <= 30 THEN '8-30 days'
        ELSE 'More than 30 days'
    END                                                 AS days_before_signup,
    COUNT(*)                                            AS txns,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)  AS pct_of_invalid
FROM early
GROUP BY days_before_signup
ORDER BY MIN(days_early);


-- name: validation_users
-- Business question: If the impossible transactions are removed, how many users
-- lose some of their history, and how many lose all of it?
WITH per_user AS (
    SELECT
        t.user_id,
        SUM(CASE WHEN t.txn_date < u.signup_date THEN 1 ELSE 0 END) AS invalid_txns,
        COUNT(*)                                                    AS all_txns
    FROM transactions AS t
    JOIN users AS u
      ON u.user_id = t.user_id
    GROUP BY t.user_id
)
SELECT
    (SELECT COUNT(*) FROM users)                                   AS signed_up_users,
    COUNT(*)                                                       AS users_with_any_txn,
    SUM(CASE WHEN invalid_txns > 0 THEN 1 ELSE 0 END)              AS users_with_some_invalid,
    SUM(CASE WHEN invalid_txns = all_txns THEN 1 ELSE 0 END)       AS users_with_only_invalid
FROM per_user;


-- name: create_valid_view
-- Handling decision: keep only transactions on or after the user's signup date.
-- Every analysis below (a-h) reads from this view, so the rule lives in one place.
DROP VIEW IF EXISTS valid_transactions;
CREATE VIEW valid_transactions AS
SELECT t.*
FROM transactions AS t
JOIN users AS u
  ON u.user_id = t.user_id
WHERE t.txn_date >= u.signup_date;


-- name: q_a
-- (a) Business question: Which acquisition channels bring in the most users,
-- and what share of all sign-ups does each channel represent?
SELECT
    acquisition_channel,
    COUNT(*)                                             AS users,
    ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)   AS pct_of_signups
FROM users
GROUP BY acquisition_channel
ORDER BY users DESC;


-- name: q_b
-- (b) Business question: Which products drive the most transaction value,
-- and how big is a typical transaction for each?
SELECT
    product,
    COUNT(*)                                                  AS txns,
    ROUND(SUM(amount), 0)                                     AS total_value,
    ROUND(AVG(amount), 0)                                     AS avg_txn_value,
    ROUND(100.0 * SUM(amount) / SUM(SUM(amount)) OVER (), 1)  AS pct_of_value
FROM valid_transactions
GROUP BY product
ORDER BY total_value DESC;


-- name: q_c
-- (c) Business question: Which counties have the most active users, and how
-- much value does each active user transact on average?
SELECT
    u.county,
    COUNT(DISTINCT v.user_id)                                    AS active_users,
    COUNT(*)                                                     AS txns,
    ROUND(SUM(v.amount), 0)                                      AS total_value,
    ROUND(SUM(v.amount) / COUNT(DISTINCT v.user_id), 0)          AS value_per_active_user
FROM valid_transactions AS v
JOIN users AS u
  ON u.user_id = v.user_id
GROUP BY u.county
ORDER BY value_per_active_user DESC;


-- name: q_d
-- (d) Business question: Who are our ten most valuable users, and where did
-- they come from?
SELECT
    v.user_id,
    u.county,
    u.acquisition_channel,
    COUNT(*)                 AS txns,
    ROUND(SUM(v.amount), 0)  AS total_value
FROM valid_transactions AS v
JOIN users AS u
  ON u.user_id = v.user_id
GROUP BY v.user_id, u.county, u.acquisition_channel
ORDER BY total_value DESC
LIMIT 10;


-- name: q_e
-- (e) Business question: Which acquisition channels bring users whose average
-- transaction is larger than the overall average transaction?
SELECT
    u.acquisition_channel,
    COUNT(*)                  AS txns,
    ROUND(AVG(v.amount), 0)   AS avg_txn_value
FROM valid_transactions AS v
JOIN users AS u
  ON u.user_id = v.user_id
GROUP BY u.acquisition_channel
HAVING AVG(v.amount) > (SELECT AVG(amount) FROM valid_transactions)
ORDER BY avg_txn_value DESC;


-- name: q_f
-- (f) Business question: Within each product, which two counties generate the
-- most transaction value?
WITH county_product AS (
    SELECT
        v.product,
        u.county,
        ROUND(SUM(v.amount), 0) AS total_value,
        RANK() OVER (PARTITION BY v.product ORDER BY SUM(v.amount) DESC) AS county_rank
    FROM valid_transactions AS v
    JOIN users AS u
      ON u.user_id = v.user_id
    GROUP BY v.product, u.county
)
SELECT product, county_rank, county, total_value
FROM county_product
WHERE county_rank <= 2
ORDER BY product, county_rank;


-- name: q_g
-- (g) Business question: How is monthly transaction value trending month over
-- month, and which months are only partly covered by the data?
-- Uses a CTE, LAG and CASE WHEN.
WITH monthly AS (
    SELECT
        strftime('%Y-%m', txn_date)   AS month,
        MIN(txn_date)                 AS first_day,
        MAX(txn_date)                 AS last_day,
        COUNT(*)                      AS txns,
        ROUND(SUM(amount), 0)         AS total_value
    FROM valid_transactions
    GROUP BY strftime('%Y-%m', txn_date)
),
with_previous AS (
    SELECT
        month, first_day, last_day, txns, total_value,
        LAG(total_value) OVER (ORDER BY month) AS prev_value
    FROM monthly
)
SELECT
    month,
    txns,
    total_value,
    prev_value,
    ROUND(100.0 * (total_value - prev_value) / prev_value, 1) AS mom_growth_pct,
    CASE
        WHEN first_day > month || '-01'
          OR last_day < date(month || '-01', '+1 month', '-1 day') THEN 'Partial month'
        ELSE 'Full month'
    END AS coverage,
    CASE
        WHEN prev_value IS NULL THEN 'First month'
        WHEN total_value > prev_value THEN 'Growth'
        ELSE 'Decline'
    END AS direction
FROM with_previous
ORDER BY month;


-- name: q_h
-- (h) Business question: How quickly do users come back for their next
-- transaction, and does it differ by acquisition channel?
-- Uses a CTE, LAG and CASE WHEN.
WITH ordered AS (
    SELECT
        v.user_id,
        u.acquisition_channel,
        v.txn_date,
        LAG(v.txn_date) OVER (PARTITION BY v.user_id ORDER BY v.txn_date, v.txn_id) AS prev_txn_date
    FROM valid_transactions AS v
    JOIN users AS u
      ON u.user_id = v.user_id
),
gaps AS (
    SELECT
        acquisition_channel,
        julianday(txn_date) - julianday(prev_txn_date) AS days_since_prev,
        CASE
            WHEN julianday(txn_date) - julianday(prev_txn_date) <= 7  THEN 'Within 7 days'
            WHEN julianday(txn_date) - julianday(prev_txn_date) <= 30 THEN '8-30 days'
            ELSE 'More than 30 days'
        END AS return_window
    FROM ordered
    WHERE prev_txn_date IS NOT NULL
)
SELECT
    acquisition_channel,
    COUNT(*)                                                                     AS repeat_txns,
    ROUND(AVG(days_since_prev), 1)                                               AS avg_days_between_txns,
    ROUND(100.0 * SUM(CASE WHEN return_window = 'Within 7 days' THEN 1 ELSE 0 END) / COUNT(*), 1)
                                                                                 AS pct_within_7_days,
    ROUND(100.0 * SUM(CASE WHEN return_window = '8-30 days' THEN 1 ELSE 0 END) / COUNT(*), 1)
                                                                                 AS pct_8_to_30_days,
    ROUND(100.0 * SUM(CASE WHEN return_window = 'More than 30 days' THEN 1 ELSE 0 END) / COUNT(*), 1)
                                                                                 AS pct_over_30_days
FROM gaps
GROUP BY acquisition_channel
ORDER BY avg_days_between_txns;


-- name: txn_detail
-- Business question (feeds the KPI scorecard, RFM and cohorts): every transaction
-- with its user's attributes and a flag for the signup-date problem, so the
-- notebook can compare KPIs with and without the invalid rows.
SELECT
    t.txn_id,
    t.user_id,
    t.txn_date,
    t.product,
    t.amount,
    u.signup_date,
    u.county,
    u.acquisition_channel,
    CASE WHEN t.txn_date < u.signup_date THEN 1 ELSE 0 END AS before_signup
FROM transactions AS t
JOIN users AS u
  ON u.user_id = t.user_id
ORDER BY t.txn_id;


-- name: experiment_summary
-- Business question: How many users saw each onboarding screen, and what share
-- of them converted? (A = current screen, B = simplified screen)
SELECT
    "group",
    COUNT(*)                          AS users,
    SUM(converted)                    AS conversions,
    ROUND(100.0 * AVG(converted), 2)  AS conversion_rate_pct
FROM experiment
GROUP BY "group"
ORDER BY "group";


-- name: experiment_users
-- Business question: Were groups A and B alike before the test? Each experiment
-- user with their county, channel and signup month, for the balance check.
SELECT
    e.user_id,
    e."group",
    e.converted,
    u.county,
    u.acquisition_channel,
    strftime('%Y-%m', u.signup_date) AS signup_month
FROM experiment AS e
JOIN users AS u
  ON u.user_id = e.user_id
ORDER BY e.user_id;
