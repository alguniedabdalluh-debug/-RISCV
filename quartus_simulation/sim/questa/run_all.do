# Run from the repository root:
# vsim -c -do quartus_simulation/sim/questa/run_all.do
#
# Each test runs in its own Questa process. This is intentional: the
# testbenches call $finish, which exits a command-line simulator process.

onerror {puts stderr "ERROR: Questa orchestration failed; see build/questa_run_all.log"; quit -code 1}
onbreak {puts stderr "ERROR: Questa orchestration was interrupted"; quit -code 1}
file mkdir build
transcript file build/questa_run_all.log
transcript on

set scripts [list \
  quartus_simulation/sim/questa/run_i2c.do \
  quartus_simulation/sim/questa/run_i2c_filter.do \
  quartus_simulation/sim/questa/run_integration.do \
  quartus_simulation/sim/questa/run_core_smoke.do \
  quartus_simulation/sim/questa/run_fpga_demo.do]

foreach script $scripts {
  if {![file exists $script]} {
    puts stderr "ERROR: Test script not found: $script"
    quit -code 2
  }
}

foreach script $scripts {
  set child_log "build/[file rootname [file tail $script]].driver.log"
  puts "=== START: $script ==="
  if {[catch {exec vsim -c -do $script > $child_log 2>@1} result]} {
    puts stderr "FAIL: $script"
    puts stderr "Questa returned an error: $result"
    puts stderr "Inspect child output: $child_log"
    quit -code 1
  }
  puts "PASS: $script (child process exited successfully)"
  puts "Child output: $child_log"
}

puts "PASS: all five Questa test processes completed successfully"
quit -f
