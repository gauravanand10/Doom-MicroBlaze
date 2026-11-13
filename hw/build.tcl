# Full project-mode synthesis, implementation, reports, bitstream and XSA.
# Vivado's managed runs are used so packaged IP is synthesized through its
# generated OOC products before the top-level design is elaborated.
set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir .. ..]]
set project_dir [file join $root hw vivado_proj kc705_doom]
set xpr [file join $project_dir kc705_doom.xpr]
# KC705_RESUME=1 (scripts\resume_hw.bat) reuses the existing project and its
# completed IP (OOC) synthesis runs; only top-level synthesis and
# implementation are re-run, so constraint/RTL-top fixes cost minutes, not hours.
set resume [expr {[info exists ::env(KC705_RESUME)] && $::env(KC705_RESUME) eq "1" && [file exists $xpr]}]
if {!$resume} {
    source [file join $root hw tcl create_project.tcl]
}
open_project $xpr
# The KC705 MIG plus the MicroBlaze OOC netlists exceed this workstation's
# available memory when several Vivado helper runs fan out simultaneously.
set_param general.maxThreads 2

set result_dir [file join $root results]
set release_dir [file join $result_dir release]
file mkdir $result_dir
file mkdir $release_dir
# Run products are named after the top module (kc705_top), not the project.
set top_name [get_property top [current_fileset]]

# Wait for a managed run without trusting a single wait_on_run: on Windows the
# wait can return early ("Internal Interrupt received") while the run keeps
# going. Keep waiting while the run is active and its log is still growing;
# fail only on a real error or a stall of more than 45 minutes.
proc kc705_wait_run {run} {
    set log [file join [get_property DIRECTORY [get_runs $run]] runme.log]
    set last_size -1
    set last_change [clock seconds]
    while {1} {
        if {[catch {wait_on_run -timeout 5 $run} msg]} {
            puts "INFO: wait_on_run $run returned early ($msg); still waiting"
        }
        set status [get_property STATUS [get_runs $run]]
        set progress [get_property PROGRESS [get_runs $run]]
        if {[string match "*Complete*" $status] || [string match "*ERROR*" $status] ||
            [string match "*Failed*" $status] || [string match "*Cancelled*" $status]} {
            return $status
        }
        if {[string match "Not started" $status]} { return $status }
        set size [expr {[file exists $log] ? [file size $log] : 0}]
        if {$size != $last_size} {
            set last_size $size
            set last_change [clock seconds]
        } elseif {[clock seconds] - $last_change > 45*60} {
            error "$run stalled for 45 minutes with status '$status'; see $log"
        }
        puts "[clock format [clock seconds] -format %H:%M:%S] $run: $status ($progress)"
    }
}

puts "Starting managed synthesis run for kc705_top"
if {$resume} {
    # Top-level synthesis reads the (possibly updated) constraints; completed
    # IP out-of-context runs are kept. IP runs left half-done by a killed
    # build are reset so launch_runs restarts them cleanly.
    foreach run [get_runs -filter {IS_SYNTHESIS && NAME != synth_1}] {
        set st [get_property STATUS $run]
        if {![string match "*Complete*" $st]} {
            puts "Resetting incomplete IP run $run ($st)"
            catch {reset_run $run}
        }
    }
    catch {reset_run synth_1}
}
launch_runs synth_1 -jobs 1
kc705_wait_run synth_1
set synth_status [get_property STATUS [get_runs synth_1]]
puts "Synthesis status: $synth_status"
if {![string match "*Complete*" $synth_status]} {
    error "Synthesis failed: $synth_status"
}
open_run synth_1
file copy -force [file join $project_dir kc705_doom.runs synth_1 ${top_name}.dcp] [file join $result_dir kc705_synth.dcp]
report_utilization -hierarchical -file [file join $result_dir utilization_synth.rpt]
report_timing_summary -delay_type min_max -file [file join $result_dir timing_synth.rpt]
report_clock_interaction -file [file join $result_dir clock_interaction_synth.rpt]
report_drc -file [file join $result_dir drc_synth.rpt]

puts "Starting managed implementation run through bitstream generation"
# A floating licence checkout can fail on a brief network drop (seen as
# "Failed to get the license ... Cannot connect to a license server"). Retry
# implementation up to 3 times, 2 minutes apart, for licence errors only.
for {set attempt 1} {$attempt <= 3} {incr attempt} {
    catch {reset_run impl_1}
    launch_runs impl_1 -to_step write_bitstream -jobs 1
    kc705_wait_run impl_1
    if {[string match "*Complete*" [get_property STATUS [get_runs impl_1]]]} break
    set impl_log [file join [get_property DIRECTORY [get_runs impl_1]] runme.log]
    set licence_error 0
    if {[file exists $impl_log]} {
        set f [open $impl_log r]
        set text [read $f]
        close $f
        set licence_error [expr {[string first "valid license was not found" $text] >= 0 ||
                                 [string first "Failed to get the license" $text] >= 0}]
    }
    if {!$licence_error || $attempt == 3} break
    puts "WARNING: implementation attempt $attempt hit a licence-server error; retrying in 2 minutes"
    after 120000
}
set impl_status [get_property STATUS [get_runs impl_1]]
puts "Implementation status: $impl_status"
if {![string match "*Complete*" $impl_status]} {
    error "Implementation or bitstream generation failed: $impl_status"
}
open_run impl_1
file copy -force [file join $project_dir kc705_doom.runs impl_1 ${top_name}.bit] [file join $release_dir kc705_doom.bit]
report_utilization -hierarchical -file [file join $result_dir utilization_impl.rpt]
report_timing_summary -delay_type min_max -file [file join $result_dir timing_impl.rpt]
report_clock_interaction -file [file join $result_dir clock_interaction_impl.rpt]
report_drc -file [file join $result_dir drc_impl.rpt]
report_power -file [file join $result_dir power_estimate.rpt]
write_hw_platform -fixed -include_bit -force -file [file join $release_dir kc705_doom.xsa]
puts "Synthesis, implementation, bitstream and XSA steps completed."
close_project
