# PesaPap Growth Analytics

PLP Academy · Data Analytics with Python · Week 5 assignment

PesaPap is a Kenyan digital-payments start-up (Send Money, Airtime, Bill Pay and Merchant Pay). In an onboarding experiment, group **B** saw a simplified sign-up screen while group **A** kept the current one. The Head of Growth asked for a KPI scorecard, answers to eight business questions in SQL, and a recommendation on whether to roll out the new screen.

This project loads the generated data into a **SQLite** database with primary and foreign keys, runs every query from `sql/queries.sql` through `pd.read_sql`, validates the data, builds a KPI scorecard with a metric dictionary, segments users with **RFM**, tracks **cohort retention** and analyses the **A/B test** (chi-square test, 95% confidence interval, power and sample size).

## Headline recommendation

**Roll out the simplified sign-up screen (B) to all new users, keeping about 10% on the current screen for four to six weeks as a holdout.** B converted **13.8%** of users against **10.5%** for A: +3.3 percentage points, a 32% relative lift (chi-square p = 0.006, 95% CI +1.0 to +5.7 points). The holdout is there because the test was under-powered (about 70% power), so the true lift is probably smaller, and because conversion is not yet linked to transaction value. See [`reports/growth_memo.md`](reports/growth_memo.md).

## Data and tables

`generate_data.py` (the brief's generator, unchanged, seed 77) writes three CSVs. The notebook loads them into `pesapap.db`:

| Table | Rows | Columns | Primary key | Foreign key |
|---|---|---|---|---|
| `users` | 3,000 | `user_id`, `signup_date` (1 Jan–30 Apr 2026), `county` (5 counties), `acquisition_channel` (Referral, Social, Agent, Search) | `user_id` | — |
| `transactions` | 12,000 | `txn_id`, `user_id`, `txn_date` (15 Jan–13 Jun 2026), `product`, `amount` (KES) | `txn_id` | `user_id` → `users.user_id` |
| `experiment` | 3,000 | `user_id`, `group` (A or B), `converted` (0 or 1) | `user_id` | `user_id` → `users.user_id` (one row per user) |

Relationships: one user has many transactions, and one experiment row.

## Data validation: the signup-date problem

The keys, missing values and amounts are all clean, but **3,737 of 12,000 transactions (31.1%), worth KES 5.0 million (31.4%), are dated before the user signed up**. They affect 1,749 users, and 227 users have only such transactions. Half of them are more than 30 days early, so a time-zone slip does not explain them.

These rows were **excluded** through a single SQL view, `valid_transactions`, which every analysis reads from. Keeping them would count activity that could not have happened, overstate value by about 46% and hide the growth trend. Moving their dates to the signup day would invent activity. The notebook compares the headline KPIs with and without the rows.

## SQL questions (a)–(h)

All queries are in [`sql/queries.sql`](sql/queries.sql), each preceded by a comment stating its business question:

| | Business question | Techniques |
|---|---|---|
| (a) | Which acquisition channels bring in the most users? | `GROUP BY`, window share |
| (b) | Which products drive the most transaction value? | aggregates, window share |
| (c) | Which counties have the most active users, and how much does each transact? | `JOIN`, `COUNT(DISTINCT)` |
| (d) | Who are the ten most valuable users? | `JOIN`, `ORDER BY`, `LIMIT` |
| (e) | Which channels' users transact above the overall average? | `HAVING` with a subquery |
| (f) | Within each product, which two counties generate the most value? | CTE, `RANK() OVER (PARTITION BY)` |
| (g) | How is monthly value trending month over month, and which months are partial? | CTE, `LAG`, `CASE WHEN`, `strftime` |
| (h) | How quickly do users come back for their next transaction, by channel? | CTE, `LAG`, `CASE WHEN`, `julianday` |

The file also holds the schema, the integrity checks, the validation queries and the queries that feed the KPI and experiment sections.

## Key results

| KPI | Value |
|---|---|
| Transaction value (valid, 15 Jan–13 Jun) | KES 10,956,778 |
| Active users / activation rate | 2,716 / 90.5% of sign-ups |
| Average transaction value | KES 1,326 |
| May transaction value / MoM growth | KES 3,365,002 / +19.8% |
| Monthly user retention, April → May | 57.2% |
| Month-1 cohort retention (complete cells) | about 56% |
| Onboarding conversion A → B | 10.5% → 13.8% |

* **Products:** Send Money carries 35% of value and Airtime 30%.
* **RFM:** Champions are 15% of active users but hold 30% of value; Champions and Loyal users together hold almost two-thirds.
* **Return rhythm:** returning users come back after 22–24 days on average.

All money figures are transaction value, not revenue (the data has no fee field). CAC cannot be calculated because there is no spend data.

## Repository layout

| Path | Contents |
|---|---|
| `generate_data.py` | The PesaPap generator from the brief, unchanged (seed 77) |
| `sql/queries.sql` | Schema, validation query and all SQL questions, each with a business-question comment |
| `pesapap_analysis.ipynb` | Database build, validation, SQL answers (a)–(h), KPI scorecard and metric dictionary, RFM, cohort retention, A/B test and recommendation |
| `figures/` | Monthly value, RFM segments, cohort retention heatmap, experiment conversion |
| `reports/growth_memo.md` | One-page memo for the Head of Growth (Result, Impact, Recommendation, Caveats) |
| `requirements.txt` | Python libraries used |

The generated CSVs and `pesapap.db` are not committed (see `.gitignore`); they are recreated when you run the project.

## How to run

```bash
git clone https://github.com/cikukabiru-bit/plp-da-a7-pesapap-growth-analytics.git
cd plp-da-a7-pesapap-growth-analytics
pip install -r requirements.txt
python generate_data.py
jupyter notebook pesapap_analysis.ipynb
```

In Jupyter, choose **Kernel → Restart & Run All**. The notebook runs `generate_data.py` itself if the CSVs are missing, rebuilds `pesapap.db` from scratch, and saves the charts to `figures/`.
