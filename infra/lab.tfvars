# Non-secret lab settings, committed and used by every workflow.
prefix    = "lab"
owner_tag = "deepak"

# Licence flags. Keep false on a free/trial tenant without Entra ID P1/P2.
# If you set has_entra_p1 = true, also add a repo variable HAS_ENTRA_P1 = true
# so the CI job that waits for sign-in logs runs.
has_entra_p1 = false
has_entra_p2 = false

# pim_eligible_user_object_id = "00000000-0000-0000-0000-000000000000"
