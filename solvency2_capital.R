library(dplyr)

if(!exists("rein_panel") || !exists("trial_totals")) {
  stop("Run simulation.R and reinsurance.R and try again!")
}

probs_check <- c(.5,.95,.99,.995)

# (!) 5 Year Cumulative Tail Comparison (Gross vs Net)
# Compare averages and high quantiles throughout the five years.
# The five year cumulative totals are longer than Solvency II's one year SCR
cum_tail_summary <- data.frame(
  metric = c("Mean", "P50 (Median)", "P95", "P99", "P99.5", "Max (1 of 1,000)"),
  gross_claims = c(
    mean(trial_totals$cum_gross_claims),
    quantile(trial_totals$cum_gross_claims,
            probs=probs_check, names=FALSE),
    max(trial_totals$cum_gross_claims)
  ),
  net_claims = c(
    mean(trial_totals$cum_net_claims),
    quantile(trial_totals$cum_net_claims,
             probs=probs_check, names=FALSE),
    max(trial_totals$cum_net_claims)
  ),
  gross_ibnr = c(
    mean(trial_totals$cum_gross_ibnr),
    quantile(trial_totals$cum_gross_ibnr,
             probs=probs_check, names=FALSE),
    max(trial_totals$cum_gross_ibnr)
  ),
  net_ibnr = c(
    mean(trial_totals$cum_net_ibnr),
    quantile(trial_totals$cum_net_ibnr,
             probs=probs_check, names=FALSE),
    max(trial_totals$cum_net_ibnr)
  ),
  stringsAsFactors=FALSE
) %>%
  mutate(
    claim_tail_reduction_pct = round(100*(1 - net_claims / gross_claims), 2),
    ibnr_tail_reduction_pct = round(100*(1 - net_ibnr / gross_ibnr), 2)
  )

# (!) Single Year Claims Summary (Gross vs Net) (!) 
# This looks at single year claim totals from rein_panel instead of 5 year 
# totals. It compares average years vs high percentile / worst single years
# Gross vs Net.
annual_tail_summary <- data.frame(
  metric = c("Mean", "P50 (Median)", "P95", "P99", "P99.5", "Max Trial Year"),
  gross_annual_claims = c(
    mean(rein_panel$gross_claims),
    quantile(rein_panel$gross_claims,
             probs=probs_check, names=FALSE),
    max(rein_panel$gross_claims)
  ),
  net_annual_claims = c(
    mean(rein_panel$net_claims),
    quantile(rein_panel$net_claims,
             probs=probs_check, names=FALSE),
    max(rein_panel$net_claims)
  ), 
  stringsAsFactors=FALSE
) %>%
  mutate(
    annual_tail_reduction_pct = round(100*(1 - net_annual_claims / gross_annual_claims), 2)
  )

# (!) Shock Cushion (Single Trial Year) (!)
# Checks how much extra above average money that is needed to reach the 99.5th
# percentile year (Gross vs Net).
gross_annual_mean <- mean(rein_panel$gross_claims)
net_annual_mean <- mean(rein_panel$net_claims)
gross_annual_p995 <- as.numeric(quantile(rein_panel$gross_claims, probs=.995))
net_annual_p995 <- as.numeric(quantile(rein_panel$net_claims, probs=.995))

# The Gap between the 99.5th percentile year and an average year
gross_annual_cushion <- gross_annual_p995 - gross_annual_mean
net_annual_cushion <- net_annual_p995 - net_annual_mean

# Stress Test: 25% severity shock applied to annual gross and net losses 
# to see how much extra cushion will be needed compared to normal losses.
shock_multiplier <- 1.25
gross_shocked_vec <- rein_panel$gross_claims * shock_multiplier
net_shocked_vec <- rein_panel$net_claims * shock_multiplier

gross_shocked_mean <- mean(gross_shocked_vec)
net_shocked_mean <- mean(net_shocked_vec)
gross_shocked_p995 <- as.numeric(quantile(gross_shocked_vec, probs=.995))
net_shocked_p995 <- as.numeric(quantile(net_shocked_vec, probs=.995))

gross_shocked_cushion <- gross_shocked_p995 - gross_shocked_mean
net_shocked_cushion <- net_shocked_p995 - net_shocked_mean

capital_shock_summary <- data.frame(
  horizon_basis = "Single Year Trial Year (Solvency II alignment)",
  gross_mean = round(gross_annual_mean, 2),
  net_mean = round(net_annual_mean, 2),
  gross_p995 = round(gross_annual_p995, 2),
  net_p995 = round(net_annual_p995, 2),
  gross_cushion_above_mean = round(gross_annual_cushion, 2),
  net_cushion_above_mean = round(net_annual_cushion, 2),
  cushion_reduction_pct = round(100*(1 - net_annual_cushion / gross_annual_cushion), 2),
  gross_shocked_p995_125pct = round(gross_shocked_p995, 2),
  net_shocked_p995_125pct = round(net_shocked_p995, 2),
  gross_shocked_cusion = round(gross_shocked_cushion, 2),
  net_shocked_cushion = round(net_shocked_cushion, 2),
  stringsAsFactors=FALSE
)

# (!) The Results with CSVs for Power BI (!)
print(paste0("Five Year Cumulative Tail Comparison (Gross vs Net)."))
print(paste0("The five year cumulative totals cover all five years and not a 
             single year Solvency II timeframe."))
print(cum_tail_summary, row.names=FALSE)

print(paste0("Single year Tail Comparison (Gross vs Net)."))
print(annual_tail_summary, row.names=FALSE)

print(paste0("Single Year Shock Cushion and 25% Stress Check."))
print(capital_shock_summary, row.names=FALSE)

write.csv(cum_tail_summary, "solvency2_5yr_tail_summary.csv", row.names = FALSE)
write.csv(annual_tail_summary, "solvency2_1yr_tail_summary.csv", row.names = FALSE)
write.csv(capital_shock_summary, "solvency2_cushion_shock_summary.csv", row.names = FALSE)
