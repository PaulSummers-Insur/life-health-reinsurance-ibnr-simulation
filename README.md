# Life & Health Reinsurance, IBNR, Solvency II and IFRS 17 Simulation

**Complete (v1)**

## Overall
This project runs a 5 Year Monte Carlo simulation of a **10,000-policy portfolio** (roughly 5,000 each for Term Life and Health) across **1,000 trials**. The goal of this project is to connect probability and loss-modeling concepts into actuarial topics such as reinsurance treaties, IBNR reserves, Solvency II capital concepts, and IFRS 17 measurements.


## Current Progress 
### Step 1: The Starting Simulation (`simulation.R`)
- **Portfolio:** Initializes 10,000 policies with line-specific premiums, Poisson claim frequencies, Term Life face amounts, and annual lapse rates (with policy termination upon Term Life death claims).
- **Claim Severity & Reporting Lags:** Pays the full face amount for Term Life claims and draws Health claim amounts from a Normal distribution (floored at `0`). Each claim gets a reporting delay from `0` to `6` months; anything past 3 months is flagged as IBNR.
- **Poisson Validation Check:** Compares Year 1 simulated Health losses against theoretical mean and standard deviation using the first and second moments of a Normal distribution floored at zero. 

### Step 2: Reinsurance and IBNR (`reinsurance.R`)
- **Reinsurance Treaties:** Applies a **25% Quota Share** across claims and premiums. Applies a **Surplus Share** on Term Life policies above a $250,000 per-life retention limit, capping total ceded amounts to never exceed the gross claim.
- **Gross vs Net IBNR:** Splits the unreported claims (`is_ibnr`) into gross, ceded, and net components, groups them by trial and year onto a full trial-year table (`rein_panel`), and summarizes five year cumulative claims across trials. 

### Step 3: Solvency II Tail and Cushion Analysis (`solvency2_capital.R`)
- **Tail Percentiles (Gross vs Net):** Compares average losses against 50th, 95th, 99th, and 99.5th percentiles with worst case Gross vs Net throughout 5 Year cumulative totals and individual trial years.
- **Shock Cushion and Stress Check:** Measures the extra cushion above average annual losses that are needed to reach the 99.5th percentile year. It applies a 25% stress check to annual gross and net loss vectors.
- **Power BI Exports:** Writes summary CSVs (`solvency2_5yr_tail_summary.csv`, `solvency2_1yr_tail_summary.csv`, and `solvency2_cushion_shock_summary.csv`) for visualization in Power BI. 

### Step 4: IFRS 17 GMM Prototype (`ifrs17_gmm.R`)
- **Fulfillment Cash Flows and Risk Adjustments:** Reconstructs the 5 Year Term Life Cohort panel trial by trial (following claims, death exits, and lapses in order), discounts premiums and death claims back at a 4% flat rate, and uses 50% of the PV net cash flow standard deviation as an estimated Risk Adjustment approximation.
- **CSM and Onerous Contract Logic:** Takes the discounted net cash flows minus the Risk Adjustment to see if the cohort starts with a positive CSM or an onerous loss, then spreads the CSM across the 5 years using active face amount as coverage units.
- **Quota Share Check:** Adds a proportional net CSM check which is scaled by `(1 - qs_rate)` (defaults to a 25% Quota Share) and prints the summary tables. This is a simplified scaling check instead of a full reinsurance held GMM calculation. 
- **BI Exports:** Writes `ifrs17_gmm_summary.csv` and `ifrs17_csm_schedule.csv` for reporting.

### Step 5: Power BI Report (`actuarial-reinsurance-solvency-ifrs17-dashboard.pbix`)
- **Executive and Reinsurance:** KPI cards and Gross vs Net quantile comparisons (5 Year Cumulative vs 1 Year Trial horizon note).
- **Solvency II Stress Check:** Baseline cushion above mean vs shocked cushion after the +25% claim stress test.
- **IFRS 17 GMM:** Present value components, Risk Adjustment, initial CSM/onerous check, and annual coverage unit runoff.
- **Visuals:**
- ![Executive and Reinsurance](screenshots/page-1-executive-reinsurance.PNG)
- ![Solvency II Stress Check](screenshots/page-2-solvency2-stress.PNG)
- ![IFRS 17 GMM](screenshots/page-3-ifrs17-gmm.PNG)


## How to Run
1. Install the required packages (`tidyr` and `dplyr`) if you do not have them installed:
```r
   install.packages(c("tidyr", "dplyr"))
   library(tidyr)
   library(dplyr)
```
2. Run the R Scripts in order (`simulation.R` then `reinsurance.R` then `solvency2_capital.R` and `ifrs17_gmm.R`) to generate the CSV exports.
3. Open `actuarial-reinsurance-solvency-ifrs17-dashboard.pbix` in Power BI Desktop to review the report, or check out the PNG snapshots in `screenshots/`.
