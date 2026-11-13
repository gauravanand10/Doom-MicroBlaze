# Package the original AXI blitter RTL as reusable Vivado IP.
set root [file normalize [file join [file dirname [file normalize [info script]]] .. ..]]
set ip_project [file join $root results tmp accel_package_project]
set ip_root [file join $root hw ip_repo axi_blit_accel_1_0]
file mkdir [file dirname $ip_root]
create_project -force accel_package_project $ip_project -part xc7k325tffg900-2
add_files -norecurse [file join $root hw rtl axi_blit_accel.sv]
set_property file_type SystemVerilog [get_files *axi_blit_accel.sv]
set_property top axi_blit_accel [get_filesets sources_1]
update_compile_order -fileset sources_1
ipx::package_project -root_dir $ip_root -vendor kc705doom -library user -taxonomy /UserIP -import_files -set_current true
set core [ipx::current_core]
set_property name axi_blit_accel $core
set_property display_name {KC705 DOOM AXI Blitter} $core
set_property description {Original conservative 2-D 32-bit copy engine with AXI4-Lite control and AXI4 memory master.} $core
set_property version 1.0 $core
ipx::check_integrity -quiet $core
ipx::save_core $core
puts "Packaged accelerator IP at $ip_root"
close_project
