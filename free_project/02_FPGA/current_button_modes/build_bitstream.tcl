set script_dir [file dirname [file normalize [info script]]]
open_project [file join $script_dir vivado etch_endpoint_modes.xpr]
reset_run synth_1
launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
open_run impl_1
report_timing_summary -file [file join $script_dir vivado timing_summary.rpt]
report_utilization -file [file join $script_dir vivado utilization.rpt]
if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {
    error "Implementation did not complete"
}
close_project
