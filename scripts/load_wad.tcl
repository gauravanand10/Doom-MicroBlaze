set root [file normalize [file join [file dirname [file normalize [info script]]] ..]]
if {$argc < 1} { error "Usage: xsdb scripts/load_wad.tcl <path-to-user-wad>" }
set wad [file normalize [lindex $argv 0]]
if {![file exists $wad]} { error "WAD file not found: $wad" }
set length [file size $wad]
if {$length < 12 || $length > 0x06000000} {
    error "WAD must be 12 bytes to 96 MiB for the reserved DDR region"
}
set f [open $wad rb]
set magic [read $f 4]
close $f
if {$magic ne "IWAD" && $magic ne "PWAD"} { error "File does not have an IWAD/PWAD header" }
connect
targets -set -filter {name =~ "MicroBlaze #0*"}
stop
dow -data $wad 0xB0000000
mwr 0xAFFFFFFC $length
disconnect
puts "Loaded WAD ($length bytes) at 0xB0000000; now download an ELF built with WAD_EMBED=0"
