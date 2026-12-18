# Step 4: IFRS 17 GMM Prototype (5 Year Term Life)
# Prototype using a flat discount rate, 50% PV CF SD Risk Adjustment,
# active face amount as coverage units, and proportional quota share scaling.

library(dplyr)
library(tidyr)

if (!exists("cohort") || !exists("all_claims")){
  stop("Run simulation.R, reinsurance.R, and solvency2_capital then Try Again!")
}

qs_rate <- if(exists("qs_share")) qs_share else .25
disc_rate <- .04
risk_adjustment_pct_of_sd <- .5

# (!) Isolates Term Life Cohort and Simulated Term Life Claims (!)
life_cohort <- cohort %>% filter(lob=="Term Life")
life_ids <- life_cohort$policy_id
n_life_initial <- nrow(life_cohort)

life_claims_raw <- all_claims %>% filter(lob=="Term Life")

# Trial by Year table for Term Life Premiums and Claims.
# (Term life annual premiums are collected at the start of the active year back
# in Step 1).
life_trial_year_claims <- if(nrow(life_claims_raw) > 0) {
  life_claims_raw %>%
    group_by(trial, year) %>%
    summarise(life_claims = sum(claim), .groups="drop")
              } else {
                data.frame(trial=integer(0), year=integer(0), 
                           life_claims=numeric(0))
              }

# (!) Rebuilding Active Term Life Policies by Trial and Year (!)
# It matches the order in simulation.R: Claims then Death Exit then Lapse
life_panel_list <- vector("list", n_trials)
for (trial in 1:n_trials) {
  is_active <- rep(TRUE, n_life_initial)
  premium_by_year <- numeric(n_years)
  claims_by_year <- numeric(n_years)
  face_by_year <- numeric(n_years)
  
  trial_claims <- life_claims_raw[life_claims_raw$trial==trial,, drop=FALSE]

  for (year in 1:n_years) {
    active_index <- which(is_active)
    if (length(active_index)==0) break
    
    premium_by_year[year] <- sum(life_cohort$premium[active_index])
    face_by_year[year] <- sum(life_cohort$face_amount[active_index])
    
    year_claims <- trial_claims[trial_claims$year==year,, drop=FALSE]
    if (nrow(year_claims)>0) {
      claims_by_year[year] <- sum(year_claims$claim)
      dead_index <- match(unique(year_claims$policy_id), life_ids)
      dead_index <- dead_index[!is.na(dead_index)]
      is_active[dead_index] <- FALSE
    }
    
    remaining_index <- which(is_active)
    if (length(remaining_index)>0) {
      lapsed <- runif(length(remaining_index)) < life_cohort$lapse_q[remaining_index]
      is_active[remaining_index[lapsed]] <- FALSE
    }
  }
  
  life_panel_list[[trial]] <- data.frame(
    trial = trial,
    year = 1:n_years,
    life_premium = premium_by_year,
    life_claims = claims_by_year,
    life_net_cf = premium_by_year - claims_by_year,
    coverage_units = face_by_year,
    stringsAsFactors=FALSE
  )
  }

life_panel <- bind_rows(life_panel_list)

# (!) Present Value, Risk Adjustment, and Initial CSM (Gross) (!)
discount_factors <- 1 / ((1 + disc_rate)^(1:n_years))

trial_pv <- life_panel %>%
  mutate(
    discount_factor = discount_factors[year],
    pv_premium = life_premium * discount_factor,
    pv_claims = life_claims * discount_factors,
    pv_net_cf = pv_premium - pv_claims
     ) %>%
  group_by(trial) %>%
  summarise(
    pv_premium_trial = sum(pv_premium),
    pv_claims_trial = sum(pv_claims),
    pv_net_cf_trial = sum(pv_net_cf),
    .groups = "drop"
  )

mean_pv_premium <- mean(trial_pv$pv_premium_trial)
mean_pv_claims <- mean(trial_pv$pv_claims_trial)
mean_pv_net_cf <- mean(trial_pv$pv_net_cf_trial)

# Risk Adjustment (50% of PV cash flow SD)
risk_adjustment_gross <- risk_adjustment_pct_of_sd * sd(trial_pv$pv_net_cf_trial)

# For IFRS 17 GMM: Positive Margin then CSM; Negative Margin -> Onerous Loss
margin_before_csm <- mean_pv_net_cf - risk_adjustment_gross
is_onerous_gross <- margin_before_csm < 0
csm_initial_gross <- if(is_onerous_gross) 0 else margin_before_csm
onerous_loss_initial_gross <- if (is_onerous_gross) abs(margin_before_csm) else 0

# (!) CSM Release Over Time Using Coverage Units (!)
average_coverage_units <- life_panel %>%
  group_by(year) %>%
  summarise(mean_coverage_units = mean(coverage_units, na.rm=TRUE), .groups="drop")

total_coverage_units <- sum(average_coverage_units$mean_coverage_units)

csm_schedule <- average_coverage_units %>%
  mutate(
    coverage_weight = if(total_coverage_units>0) mean_coverage_units / total_coverage_units else 0,
    csm_released = csm_initial_gross * coverage_weight,
    csm_ending = csm_initial_gross - cumsum(csm_released)
  )

# (!) Quota Share Reinsurance Comparison (!)
# Scales the PV cash flows and Risk Adjustment by (1 - qs_rate) for an
# estimated net view.
ra_net_qs <- risk_adjustment_gross * (1 - qs_rate)
net_qs_margin <- mean_pv_net_cf * (1 - qs_rate) - ra_net_qs
csm_initial_net_qs <- max(0, net_qs_margin)

gmm_summary <- data.frame(
  metric = c(
    "PV of Term Life Premiums (Mean)",
    "PV of Term Life Claims (Mean)",
    "PV of Net Cash Flows (Mean)",
    "Risk Adjustment (50% of PV Cash Flow SD)",
    "Initial CSM (Gross)",
    "Initial Onerous Loss (Gross)",
    paste0("Initial CSM (After ", round(qs_rate*100), "% QS Scale)")
  ),
  amount = round(c(
    mean_pv_premium,
    mean_pv_claims,
    mean_pv_net_cf,
    risk_adjustment_gross,
    csm_initial_gross,
    onerous_loss_initial_gross,
    csm_initial_net_qs
  ), 2),
  stringsAsFactors=FALSE
)

# (!) The Results with CSVs for Power BI (!)
print(paste0("IFRS 17 GMM Summary (5 Year Term Life)"))
print(gmm_summary, row.names=FALSE)

print(paste0("Annual CSM Release (Coverage Units are Active Face Amount)"))
print(csm_schedule, row.names=FALSE)

write.csv(gmm_summary, "ifrs17_gmm_summary.csv", row.names=FALSE)
write.csv(csm_schedule, "ifrs17_csm_schedule.csv", row.names=FALSE)
