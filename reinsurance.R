
library(tidyr)
library(dplyr)
if (!exists("all_claims") || !exists("sim_panel")) {
  stop("Run simulation.R first.")
}

# (!) Reinsurance Treaty Parameters (!)
# Quota share cedes a flat proportional share for every claim on both lines.
# Surplus share retains up to a retention limit per life on Term Life and
# cedes the excess share.
qs_share <- .25
life_retention <- 250000

# (!) Claim Level and IBNR Split (!)
if (nrow(all_claims) > 0){
  claims_rein <- all_claims %>%
    mutate(
      # Proportional quota share cession per claim
      qs_ceded = qs_share * claim,
        # Surplus share cession for Term Life claims that are above
        # life_retention.
        surplus_share_pct = ifelse(
            lob == "Term Life" & face_amount > life_retention,
            (face_amount - life_retention)/face_amount, 0
          ),
          surplus_ceded = claim * surplus_share_pct,
          
      # Cap the combined cessions so the ceded claims never exceed the gross
      # claim amount. 
      raw_ceded = qs_ceded + surplus_ceded,
      ceded_claim = pmin(raw_ceded, claim),
      net_claim = claim - ceded_claim,
      
      # Split unreported claims into Gross IBNR and Net IBNR 
      ibnr_gross_claim = ifelse(is_ibnr, claim, 0),
      ibnr_ceded_claim = ifelse(is_ibnr, ceded_claim, 0),
      ibnr_net_claim = ifelse(is_ibnr, net_claim, 0)
          )
} else {
  #Keeps column structure if a run makes zero claims
  claims_rein <- all_claims %>%
    mutate(
      qs_ceded = numeric(0),
      surplus_share_pct = numeric(0),
      surplus_ceded = numeric(0),
      raw_ceded = numeric(0),
      ceded_claim = numeric(0),
      net_claim = numeric(0),
      ibnr_gross_claim = numeric(0),
      ibnr_ceded_claim = numeric(0),
      ibnr_net_claim = numeric(0)
    ) }

# (!) Group Claims by Trial and Year (!)
claims_by_ty <- claims_rein %>%
  group_by(trial, year) %>%
  summarise(
    ceded_claims = sum(ceded_claim),
    net_claims = sum(net_claim),
    ibnr_ceded = sum(ibnr_ceded_claim),
    ibnr_net = sum(ibnr_net_claim),
    .groups = "drop"
  )

# Keep all trial-year rows from sim_panel and fills in 0 where there were
# no claims.
rein_panel <- sim_panel %>%
  left_join(claims_by_ty, by=c("trial", "year")) %>%
  mutate(
    ceded_claims = replace_na(ceded_claims, 0),
    net_claims = replace_na(net_claims, 0),
    ibnr_ceded = replace_na(ibnr_ceded, 0),
    ibnr_net = replace_na(ibnr_net, 0),
    # Cede premium at the quota share rate
    ceded_premium = gross_premium * qs_share,
    net_premium = gross_premium - ceded_premium
  )

# (!) 5 year Cumulative Totals by Trial (!)
trial_totals <- rein_panel %>%
  group_by(trial) %>%
  summarise(
    cum_gross_claims = sum(gross_claims),
    cum_ceded_claims = sum(ceded_claims),
    cum_net_claims = sum(net_claims),
    cum_gross_ibnr = sum(gross_ibnr),
    cum_net_ibnr = sum(ibnr_net),
    .groups = "drop"
  )

# Prints 5 year cumulative averages across each trial
print("Five year Cumulative Mean across each Trial")
print(paste0(
  "Gross Claims: $", round(mean(trial_totals$cum_gross_claims),2),
  " ; Ceded Claims: $", round(mean(trial_totals$cum_ceded_claims),2),
  " ; Net Claims: $", round(mean(trial_totals$cum_net_claims),2)
))
print(paste0(
  "Gross IBNR: $", round(mean(trial_totals$cum_gross_ibnr),2),
  " ; Net IBNR: $", round(mean(trial_totals$cum_net_ibnr),2)
))



