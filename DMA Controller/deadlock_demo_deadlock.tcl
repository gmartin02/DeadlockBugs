# =============================================================================
# deadlock_demo Deadlock Verification - JasperGold TCL Script
# =============================================================================

clear -all

# -----------------------------------------------------------------------------
# 1. ANALYZE & ELABORATE
# -----------------------------------------------------------------------------
analyze -sv12 \
    ../rtl/deadlock_demo.sv \
    ../sva/deadlock_demo_deadlock.sva

elaborate -top deadlock_demo

# -----------------------------------------------------------------------------
# 2. CLOCK & RESET
# -----------------------------------------------------------------------------
clock clk
reset rst

# -----------------------------------------------------------------------------
# 3. FORMAL ENVIRONMENT
# -----------------------------------------------------------------------------
set_prove_time_limit 3600
set_engine_mode {Hp Ht Hs}

# -----------------------------------------------------------------------------
# 4. PROVE
# -----------------------------------------------------------------------------

# Circular wait deadlock — both channels stuck in ACQUIRE_SECOND
prove -property { \
    deadlock_demo.deadlock_checker.p_deadlock_state_stable \
    deadlock_demo.deadlock_checker.p_deadlock_grants_frozen \
}

# Liveness violations — neither channel ever completes
prove -property { \
    deadlock_demo.deadlock_checker.p_channel_a_never_done \
    deadlock_demo.deadlock_checker.p_channel_b_never_done \
}

# -----------------------------------------------------------------------------
# 5. REPORTS
# -----------------------------------------------------------------------------
report -all              -file deadlock_demo_results.txt  -force
report -csv              -file deadlock_demo_results.csv  -force
report -results -detailed -file deadlock_demo_details.txt -force
