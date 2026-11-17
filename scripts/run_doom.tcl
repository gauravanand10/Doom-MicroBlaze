# xsdb: configure the FPGA, reset the MicroBlaze, download the DOOM ELF, run.
# Usage: xsdb scripts/run_doom.tcl [-noprogram] [elf] [bit]   (from the repo root)
# -noprogram keeps the current FPGA configuration (and DDR contents): use it
# after scripts\load_wad.bat, because reconfiguring the FPGA loses DDR data.
set root [file normalize [file join [file dirname [file normalize [info script]]] ..]]
set elf [file join $root release doom_kc705.elf]
# A local build (results/release) wins; otherwise use the prebuilt release/ bitstream.
set bit [file join $root results release kc705_doom.bit]
if {![file exists $bit]} { set bit [file join $root release kc705_doom.bit] }
set program 1
set args {}
foreach a $argv { if {$a eq "-noprogram"} { set program 0 } else { lappend args $a } }
if {[llength $args] > 0} { set elf [file normalize [lindex $args 0]] }
if {[llength $args] > 1} { set bit [file normalize [lindex $args 1]] }
if {![file exists $elf]} { error "Missing ELF: $elf" }
if {$program && ![file exists $bit]} { error "Missing bitstream: $bit" }
connect
if {$program} {
    puts "Configuring FPGA with $bit"
    targets -set -filter {name =~ "xc7k325t*"}
    fpga -file $bit
    after 2000
}
targets -set -filter {name =~ "MicroBlaze #0*"}
stop
if {$program} { rst -processor }
puts "Downloading $elf (the embedded WAD makes this take a little while)"
dow $elf
con
disconnect
puts "DOOM started. Open the USB-UART at 115200 8N1 (scripts\\open_uart.bat COMx)."
