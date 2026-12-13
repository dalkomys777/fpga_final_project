set project_dir [file normalize "./vivado"]
create_project clock_stopwatch $project_dir -part xc7s75fgga484-1 -force
add_files ./src/clock_stopwatch_top.v
add_files -fileset constrs_1 ./constraints/clock_stopwatch.xdc
add_files -fileset sim_1 ./sim/tb_clock_stopwatch.v
set_property top clock_stopwatch_top [current_fileset]
set_property top tb_clock_stopwatch [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1
puts "Created: $project_dir/clock_stopwatch.xpr"
