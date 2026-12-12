# Memo: roll out the simplified sign-up screen, with a holdout

**To:** Head of Growth, PesaPap
**From:** Growth Analytics
**Date:** June 2026
**Data:** 3,000 users, 12,000 transactions (15 Jan–13 Jun 2026) and the onboarding experiment (full analysis in `pesapap_analysis.ipynb`)

---

## Result

The simplified sign-up screen (**B**) converts more users than the current screen (**A**).

| | Users | Converted | Conversion rate |
|---|---|---|---|
| A: current screen | 1,443 | 151 | 10.5% |
| B: simplified screen | 1,557 | 215 | **13.8%** |

* B is **3.3 percentage points higher**, a **32% relative lift**.
* The difference is statistically significant (chi-square p = 0.006). The 95% confidence interval for the gain is **+1.0 to +5.7 points**, so B is very unlikely to be worse than A.
* The two groups were alike on county, acquisition channel and signup month, so the gap comes from the screen, not from who saw it.

## Impact

* PesaPap signs up about **750 users a month**. At the measured lift, B would add about **25 extra converted users a month** (range 8–43), or about 300 a year.
* If those users behave like May's average active user (about KES 1,990 a month), each month's extra intake adds roughly **KES 50,000 a month in transaction value** (range KES 15,000–85,000), building up as each new month's users are added. These are transaction values, not revenue; revenue is PesaPap's fee share of them.
* This lands on a growing base: May was the best month so far (KES 3.37 million, **+20%** on April), and about **57%** of users come back the month after they are active.

## Recommendation

**Roll out screen B to all new users, but keep about 10% of new users on screen A for four to six weeks as a holdout.**

The change is cheap and low-risk, and even the cautious estimate (+1 point) is worth having. The holdout confirms the lift at full scale and shows whether B's extra users go on to transact. During the holdout, track:

1. conversion rate by screen,
2. the share of new users who make a first transaction within 30 days,
3. transaction value per new user, and
4. month-1 retention of the new cohorts.

Two follow-ups for the data team: **fix the transaction date / user mapping** (see caveats), and **add marketing spend and fee data** so CAC and revenue can join the KPI scorecard.

## Caveats

* **The lift is probably overstated.** To reliably detect a 3-point lift the test needed about 1,900 users per group; it had about 1,500 (roughly 70% power). Tests this size that come out significant tend to exaggerate the effect, so plan on a gain in the lower half of the range.
* **Uneven split.** Users were split 48% A / 52% B instead of 50/50 (p ≈ 0.04). This can happen by chance and the groups are otherwise balanced, but engineering should confirm that every assignment was logged.
* **Conversion is not linked to spending.** The experiment records whether a user converted, not what they transacted afterwards, so the value impact above is an estimate.
* **31% of transactions are dated before the user signed up** (3,737 rows, KES 5.0 million). They were excluded because a payment cannot precede the account. Keeping them would overstate value by about 46% and hide the growth trend (+3% instead of +20% for May). The source system needs fixing.
* June is incomplete (data ends 13 June), so June figures are not comparable with full months.
