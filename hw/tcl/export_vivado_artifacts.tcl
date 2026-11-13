# Export the reviewable artefacts of a built Vivado project into vivado/:
# block design (.bd, diagram, recreate Tcl, wrapper), routed checkpoint, and
# extra reports from the routed design. Optionally archive the whole project.
# Usage (Vivado batch): -tclargs <path/to/kc705_doom.xpr> [archive]
set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir .. ..]]
set xpr [file normalize [file join $root hw vivado_proj kc705_doom kc705_doom.xpr]]
if {$argc > 0 && [lindex $argv 0] ne ""} { set xpr [file normalize [lindex $argv 0]] }
set do_archive [expr {[lsearch $argv archive] >= 0}]
if {![file exists $xpr]} { error "Project not found: $xpr (run scripts\\build_hw.bat first)" }
set out [file join $root vivado]
foreach d {block_design checkpoints reports} { file mkdir [file join $out $d] }
set proj_dir [file dirname $xpr]

open_project $xpr
puts "Opened $xpr"

# ---- block design
set bd_file [lindex [get_files -quiet kc705_system.bd] 0]
if {$bd_file eq ""} { error "kc705_system.bd not found in the project" }
file copy -force $bd_file [file join $out block_design kc705_system.bd]
open_bd_design $bd_file
write_bd_tcl -force [file join $out block_design kc705_system_recreate.tcl]
foreach fmt {svg pdf} {
    if {[catch {write_bd_layout -force -format $fmt -orientation landscape \
            -file [file join $out block_design kc705_system.$fmt]} msg]} {
        puts "WARNING: write_bd_layout $fmt failed: $msg"
    }
}
set wrapper [lindex [get_files -quiet kc705_system_wrapper.v] 0]
if {$wrapper ne ""} { file copy -force $wrapper [file join $out block_design kc705_system_wrapper.v] }
close_bd_design [current_bd_design]

# ---- routed checkpoint (GitHub rejects files over 100 MB)
set dcp [file join $proj_dir kc705_doom.runs impl_1 kc705_top_routed.dcp]
if {[file exists $dcp]} {
    set mb [expr {[file size $dcp] / 1048576.0}]
    if {$mb < 95.0} {
        file copy -force $dcp [file join $out checkpoints kc705_top_routed.dcp]
        puts [format "Copied routed checkpoint (%.1f MB)" $mb]
    } else {
        puts [format "Routed checkpoint is %.1f MB: too large for GitHub, not copied" $mb]
    }
} else {
    puts "WARNING: no routed checkpoint at $dcp"
}

# ---- extra reports from the routed design
open_run impl_1
set r [file join $out reports]
report_utilization -file [file join $r utilization_summary.rpt]
report_clock_utilization -file [file join $r clock_utilization.rpt]
report_clocks -file [file join $r clocks.rpt]
report_io -file [file join $r io.rpt]
report_timing -max_paths 20 -sort_by group -file [file join $r timing_worst_paths.rpt]
catch {report_methodology -file [file join $r methodology.rpt]}
report_route_status -file [file join $r route_status.rpt]
close_design

# ---- optional: the complete project as one zip (attach to a GitHub Release)
if {$do_archive} {
    set zip [file join $root results kc705_doom_project.xpr.zip]
    file mkdir [file dirname $zip]
    archive_project -force -include_config_settings $zip
    puts "Archived project: $zip ([expr {[file size $zip] / 1048576}] MB)"
}
close_project
puts "Vivado artefacts exported to $out"
