# Life & Health Reinsurance, IBNR, Solvency II and IFRS 17 Simulation

**Status:** Work in Progress (WIP) - Building one part at a time in R.

## Overall
This project runs a 5 year Monte Carlo simulation of a **10,000-policy portfolio** (5,000 each for Term Life and Health) across **1,000 trials**. The goal of this project is to connect probability and loss-modeling concepts into actuarial topics such as reinsurance treaties, IBNR reserves, Solvency II capital concepts, and IFRS 17 measurements.


## Current Progress 
### Step 1: The Starting Simulation (`simulation.R`)
- **Portfolio:** Initializes 10,000 policies with line-specific premiums, Poisson claim frequencies, Term Life face amounts, and annual lapse rates (with policy termination upon Term Life death claims).
- **Claim Severity & Reporting Lags:** Pays the full face amount for Term Life claims and draws Health claim amounts from a Normal distribution (floored at `0`). Each claim gets a reporting delay from `0` to `6` months; anything past 3 months is flagged as IBNR.
- **Poisson Validation Check:** Compares Year 1 simulated Health losses against theoretical mean and standard deviation using the first and second moments of a Normal distribution floored at zero. 

### Step 2: Reinsurance and IBNR (`reinsurance.R`)
- **Reinsurance Treaties:** Applies a **25% Quota Share** across claims and premiums. Applies a **Surplus Share** on Term Life policies above a $250,000 per-life retention limit, capping total ceded amounts to never exceed the gross claim.
- **Gross vs Net IBNR:** Splits the unreported claims (`is_ibnr`) into gross, ceded, and net components, groups them by trial and year onto a full trial-year table (`rein_panel`), and summarizes five year cumulative trials across trials. 


## How to Run
1. Install the required packages (`tldyr` and `dyplr`) if you do not have them installed:
```r
   install.packages(c("tidyr", "dplyr"))
