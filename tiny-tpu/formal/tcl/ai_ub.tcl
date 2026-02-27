#===========================================================
# ai_ub_run.tcl
# JasperGold / Jasper Formal run script
# Structure matches your screenshot: analyze RTL via filelist,
# then analyze props + bind, elaborate, set clock/reset, prove.
#===========================================================

# Clean start (optional)
catch {clear -all}

# ----------------------------------------------------------
# Move to repo root deterministically:
# This script is expected at:  <repo>/formal/tcl/ai_ub_run.tcl
# Repo root becomes:           <repo>/
# ----------------------------------------------------------
set REPO_ROOT [file normalize [file join [file dirname [info script]] ../..]]
cd $REPO_ROOT
puts "INFO: REPO_ROOT = $REPO_ROOT"
puts "INFO: PWD       = [pwd]"

# ----------------------------------------------------------
# 1) Parse/analyze RTL (filelist should contain ONLY RTL)
# ----------------------------------------------------------
# Expect: <repo>/formal/filelists/rtl.f
analyze -sv -f formal/filelists/rtl.f

# ----------------------------------------------------------
# 2) Compile properties + bind
#    (these are the two files you asked for)
# ----------------------------------------------------------
# Expect:
#   <repo>/formal/props/ai_ub_props.sv
#   <repo>/formal/binds/ai_ub_bind.sv
analyze -sv \
  formal/props/ai_ub_props.sv \
  formal/binds/ai_ub_bind.sv

# ----------------------------------------------------------
# 3) Elaborate the design (NOTE: module name, not file name)
# ----------------------------------------------------------
# Your UB module name is: unified_buffer
elaborate -top unified_buffer

# ----------------------------------------------------------
# 4) Define clock and reset (match your UB ports)
# ----------------------------------------------------------
clock clk
reset -expression {rst}

# ----------------------------------------------------------
# 5) Prove all properties (assert + cover)
# ----------------------------------------------------------
prove -all

# ----------------------------------------------------------
# 6) Optional: write a summary report (uncomment if you want)
# ----------------------------------------------------------
# report -all -file fpv_report.txt -force
