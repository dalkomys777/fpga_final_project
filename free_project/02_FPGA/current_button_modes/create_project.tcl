set script_dir [file dirname [file normalize [info script]]]
set project_dir [file join $script_dir vivado]

create_project etch_endpoint_modes $project_dir -part xc7s75fgga484-1 -force
add_files [list \
    [file join $script_dir src spi_packet_rx.v] \
    [file join $script_dir src endpoint_detector.v] \
    [file join $script_dir src etch_endpoint_top.v]]
add_files -fileset sim_1 [file join $script_dir sim tb_etch_endpoint.v]
add_files -fileset constrs_1 [file join $script_dir constraints etch_endpoint.xdc]

set_property top etch_endpoint_top [get_filesets sources_1]
set_property top tb_etch_endpoint [get_filesets sim_1]
set_property target_language Verilog [current_project]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
close_project
