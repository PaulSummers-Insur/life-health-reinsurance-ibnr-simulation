# 5-year Monte Carlo Simulation for a 10,000 policy Health and Term Life 
# Portfolio across 1,000 trials.
#This is validated against Compound Poisson Moments

set.seed(4)

n_years <- 5
n_policies <- 10000
n_trials <- 1000

# (!) Cohort Setup (!)
# This splits policies 50/50 between 5-year Health and Term Life
lob_vec <- sample(c("Term Life", "Health"), size=n_policies, replace=TRUE, 
                  prob=c(0.5, 0.5))

# Different face amounts for Term Life (0 for Health).
# Supports Stochastic Surplus Share Modeling later
face_amount <- ifelse(
  lob_vec == "Term Life",
  sample(c(100000, 250000, 500000, 1000000), size=n_policies, replace=TRUE, 
         prob=c(0.45, 0.30, 0.18, 0.07)),0)

# The annual baseline assumptions
annual_premium <- ifelse(lob_vec == "Term Life", face_amount * 0.005, 1400)
base_freq <- ifelse(lob_vec == "Term Life", 0.0035, 0.22)  
lapse_rate     <- ifelse(lob_vec == "Term Life", 0.06, 0.10)    

#Health severity ~N(mean,sd) floored at 0
severity_mean <- 4200
severity_sigma <- 1800

cohort <- data.frame(
  policy_id = 1:n_policies,
  lob = lob_vec,
  face_amount = face_amount,
  premium = annual_premium,
  lambda = base_freq,
  lapse_q = lapse_rate,
  stringsAsFactors=FALSE
)

# (!) Reporting the Lag Distribution (IBNR) (!)
# The delay in months from the claim occurring to the report.
# Lags over three months will be flagged as IBNR
lag_vals <- 0:6
lag_probs <- c(0.40, 0.25, 0.15, 0.10, 0.05, 0.03, 0.02)

# (!) Running the Monte Carlo Simulation (!)
trial_list <- list()
claims_list <- list()

for (trial in 1:n_trials) {
  active <- rep(TRUE, n_policies)
  premium_year <- numeric(n_years)
  claims_year <- numeric(n_years)
  ibnr_year <- numeric(n_years)
  n_active_year <- integer(n_years)
  year_claims_df <- list()
  
  for (year in 1:n_years) {
    active_index <- which(active)
    n_active <- length(active_index)
    n_active_year[year] <- n_active
    if (n_active == 0) break
    
    # Collecting annual premiums at the start of the year from active policies.
    premium_year[year] <- sum(cohort$premium[active_index])
    
    # Take claim counts per active policy and expands indices to match total
    # claims.
    claim_count <- rpois(n_active, lambda = cohort$lambda[active_index])
    total_claims <- sum(claim_count)
    
    if (total_claims > 0) {
      hit_index <- rep(active_index, times = claim_count)
      hit_lob <- cohort$lob[hit_index]
      
      # Life claims pay the face amount.
      # Health claims draw from the Normal Distribution floored at 0.
      claim_amount <- numeric(total_claims)
      is_life <- hit_lob == "Term Life"
      claim_amount[is_life] <- cohort$face_amount[hit_index[is_life]]
      claim_amount[!is_life] <- pmax(
        rnorm(sum(!is_life), mean = severity_mean, sd = severity_sigma),
        0
      )
      
      lag_draws <- sample(lag_vals, size = total_claims, replace = TRUE, prob = lag_probs)
      ibnr_flag <- lag_draws > 3
      
      claims_year[year] <- sum(claim_amount)
      ibnr_year[year] <- sum(claim_amount[ibnr_flag])
      
      year_claims_df[[year]] <- data.frame(
        trial = trial,
        year = year,
        policy_id = hit_index,
        lob = hit_lob,
        face_amount = cohort$face_amount[hit_index],
        claim = claim_amount,
        lag_m = lag_draws,
        is_ibnr = ibnr_flag,
        stringsAsFactors = FALSE
      )
      
      # Term Life policies are terminated once a death claim occurs.
      active[unique(hit_index[is_life])] <- FALSE
    }
    
    # Applies year-end voluntary lapses to policies that are still active
    remaining_index <- which(active)
    if (length(remaining_index) > 0) {
      lapse_draw <- runif(length(remaining_index)) < cohort$lapse_q[remaining_index]
      active[remaining_index[lapse_draw]] <- FALSE
    }
  }
  
  trial_list[[trial]] <- data.frame(
    trial = trial,
    year = 1:n_years,
    active_pols = n_active_year,
    gross_prem = premium_year,
    gross_claims = claims_year,
    gross_ibnr = ibnr_year
  )
  
  claims_list[[trial]] <- do.call(rbind, year_claims_df)
}

sim_panel <- do.call(rbind, trial_list)
all_claims <- do.call(rbind, claims_list)




# (!) Analytical Check: Year 1 Health Aggregate Losses (!)
# We compare simulated Year 1 Health losses against our compound Poisson mean
# and SD (claim severity is floored at 0).
n_health_policies <- sum(cohort$lob=="Health")
health_lambda <- unique(cohort$lambda[cohort$lob=="Health"])
expected_health_claims <- n_health_policies * health_lambda

# Standard normal z-score is at floor 0 consistent to CDF/PDF terms
z_floor <- -severity_mean / severity_sigma
prob_positive <- 1 - pnorm(z_floor)
density_floor <- dnorm(z_floor)

# First and second moments of Normal(severity_mean, severity_sigma) floored at 0
mean_claim_pos <- severity_mean * prob_positive + severity_sigma * density_floor
second_moment_pos <- (severity_mean^2 + severity_sigma^2) * prob_positive +
                    severity_mean * severity_sigma * density_floor

# Compound Poisson moments for aggregate losses are shown as: 
# E[S] = lambda * E[X], SD(S) = sqrt(lambda * E[X^2])
expected_loss_y1 <- expected_health_claims * mean_claim_pos
sd_loss_y1 <- sqrt(expected_health_claims * second_moment_pos)

# Aggregate Year 1 Health losses by trial.
# Filling in 0 for trials with no Health claims.

y1_health_subset <- subset(all_claims, year==1 & lob=="Health")
y1_health_by_trial <- tapply(
  y1_health_subset$claim,
  factor(y1_health_subset$trial, levels = 1:n_trials),
  sum,
  default = 0
)
y1_health_losses <- as.numeric(y1_health_by_trial)


print(paste0("Expected E[S]: ", round(expected_loss_y1, 2),
             " | Simulation Mean: ", round(mean(y1_health_losses), 2)))
print(paste0("Expected SD(S): ", round(sd_loss_y1, 2),
             " | Simulation SD: ", round(sd(y1_health_losses), 2)))
















