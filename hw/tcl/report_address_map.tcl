set root [file normalize [file join [file dirname [file normalize [info script]]] .. ..]]
open_project [file join $root hw vivado_proj kc705_doom kc705_doom.xpr]
open_bd_design [file join $root hw vivado_proj kc705_doom kc705_doom.srcs sources_1 bd kc705_system kc705_system.bd]
set output [open [file join $root results address_map_vivado.rpt] w]
foreach space_name {/microblaze_0/Data /microblaze_0/Instruction /video_out_0/M_AXI /axi_blit_accel_0/M_AXI} {
    set space [get_bd_addr_spaces -quiet $space_name]
    if {[llength $space]} {
        puts $output "SPACE $space"
        foreach seg [get_bd_addr_segs -of_objects $space] {
            set properties [list_property $seg]
            set offset NA
            set range NA
            if {[lsearch -exact $properties OFFSET] >= 0} { set offset [get_property OFFSET $seg] }
            if {[lsearch -exact $properties RANGE] >= 0} { set range [get_property RANGE $seg] }
            puts $output "  SEG $seg OFFSET=$offset RANGE=$range"
        }
    }
}
close $output
close_project
