"""Customer churn classifier."""

FEATURES_NUMERIC = ["tenure_months", "monthly_charges", "support_tickets"]
FEATURES_CATEGORICAL = ["contract", "region"]
FEATURES = FEATURES_NUMERIC + FEATURES_CATEGORICAL
LABEL = "churned"
# Never a model input; used only to measure fairness (Enterprise tier).
SENSITIVE = "age_band"
