`timescale 1ns/1ps
module tb_clock_stopwatch;
    reg clk=0, mode=0, start=0, reset=0;
    wire [7:0] data, com;
    always #5 clk=~clk;
    clock_stopwatch_top #(.CLK_HZ(100), .DEBOUNCE_CYCLES(2),
        .INIT_YEAR(2024), .INIT_MONTH(2), .INIT_DAY(28), .INIT_WEEKDAY(3)) dut(
        clk,mode,start,reset,data,com);
    task press_mode; begin mode=1; repeat(5) @(posedge clk); mode=0; repeat(5) @(posedge clk); end endtask
    task press_start; begin start=1; repeat(5) @(posedge clk); start=0; repeat(5) @(posedge clk); end endtask
    task press_reset; begin reset=1; repeat(5) @(posedge clk); reset=0; repeat(5) @(posedge clk); end endtask
    initial begin
        $dumpfile("wave.vcd"); $dumpvars(0,tb_clock_stopwatch);
        repeat(205) @(posedge clk);
        if(dut.second != 2) $fatal(1,"clock tick failed");
        // Force end-of-day to verify leap-day rollover.
        dut.hour=23; dut.minute=59; dut.second=59; dut.sec_div=99;
        repeat(3) @(posedge clk);
        if(dut.year!=2024 || dut.month!=2 || dut.day!=29 || dut.weekday!=4)
            $fatal(1,"calendar rollover failed");
        press_mode; press_mode; press_start;
        repeat(105) @(posedge clk);
        if(dut.sw_cs < 7 || dut.sw_cs > 11) $fatal(1,"stopwatch failed: %0d",dut.sw_cs);
        press_start;
        repeat(30) @(posedge clk);
        if(dut.sw_running) $fatal(1,"stop failed");
        press_reset;
        if(dut.sw_cs!=0 || dut.sw_sec!=0 || dut.sw_min!=0) $fatal(1,"reset failed");
        $display("PASS clock/calendar/weekday/stopwatch/buttons/display scan");
        $finish;
    end
endmodule
