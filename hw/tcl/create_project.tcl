# Reproducible project creation. Invoke through scripts/run_vivado_script.bat.
set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir .. ..]]
# The custom blitter is packaged from its original RTL before the catalog scan.
source [file join $root hw tcl package_accel.tcl]
set project_dir [file join $root hw vivado_proj kc705_doom]
file mkdir $project_dir
set_param board.repoPaths [list [file join $root hw board_files]]
create_project -force kc705_doom $project_dir -part xc7k325tffg900-2
set_property board_part xilinx.com:kc705:part0:1.6 [current_project]
set_property target_language Verilog [current_project]
set_property simulator_language Mixed [current_project]
set_property ip_repo_paths [list [file join $root hw ip_repo]] [current_project]
update_ip_catalog -rebuild
add_files -fileset constrs_1 [file join $root hw constraints kc705_top.xdc]
add_files -norecurse [glob [file join $root hw rtl *.sv]]
set verilog_files [glob -nocomplain [file join $root hw rtl *.v]]
if {[llength $verilog_files] > 0} { add_files -norecurse $verilog_files }
set_property file_type SystemVerilog [get_files -of_objects [get_filesets sources_1] *.sv]
# Vivado module references require Verilog/VHDL top files. These wrappers use
# only the Verilog-2001 subset; their lower-level RTL may remain SystemVerilog.
set_property file_type Verilog [get_files -of_objects [get_filesets sources_1] *kc705_video_system.sv]
set_property file_type Verilog [get_files -of_objects [get_filesets sources_1] *axi_video_ctrl.sv]
update_compile_order -fileset sources_1
source [file join $root hw tcl create_bd.tcl]
set bd_file [file join $project_dir kc705_doom.srcs sources_1 bd kc705_system kc705_system.bd]
make_wrapper -files [get_files $bd_file] -top -import
update_compile_order -fileset sources_1
set_property top kc705_top [get_filesets sources_1]
puts "KC705_DOOM project created: $project_dir"
close_project
