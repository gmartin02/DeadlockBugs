# Clean start (optional)
catch {clear -all}

# Move to repo root deterministically:
# run.tcl is in:   <repo>/formal/tcl/run.tcl
# repo root is:    <repo>/
set REPO_ROOT [file normalize [file join [file dirname [info script]] ../..]]
cd $REPO_ROOT
puts "INFO: REPO_ROOT = $REPO_ROOT"
puts "INFO: PWD       = [pwd]"

# 1) Parse/analyze SV (use a filelist instead of hand-typing dozens of files)
# rtl.f should contain ONLY RTL (typically src/*.sv)
analyze -sv -f formal/filelists/rtl.f

# Compile properties + bind
analyze -sv formal/props/tpu_props.sv formal/binds/bind.sv

# 2) Elaborate the design (NOTE: module name, not file name)
# Example: if tpu.sv contains "module tpu (...)" then use -top tpu
elaborate -top tpu

# 3) Define clock and reset (rename to match your actual top ports)
clock clk
reset -expression {rst}

# 4) Prove all properties (assert + cover)
prove -all

# 5) Summary report
report -all -file fpv_report.txt -force
