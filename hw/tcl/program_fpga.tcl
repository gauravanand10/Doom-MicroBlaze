set script_dir [file dirname [file normalize [info script]]]
set root [file normalize [file join $script_dir .. ..]]
set bit_file [file join $root results release kc705_doom.bit]
if {![file exists $bit_file]} { error "Missing bitstream: $bit_file" }
open_hw_manager
connect_hw_server
open_hw_target
set devices [get_hw_devices -quiet xc7k325t_0]
if {[llength $devices] == 0} { set devices [get_hw_devices -quiet] }
if {[llength $devices] == 0} { error "No JTAG FPGA device found" }
set device [lindex $devices 0]
current_hw_device $device
refresh_hw_device -update_hw_probes false $device
set_property PROGRAM.FILE $bit_file $device
program_hw_devices $device
close_hw_target
disconnect_hw_server
close_hw_manager
puts "Programmed $bit_file"
