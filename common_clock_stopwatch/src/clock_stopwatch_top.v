`timescale 1ns/1ps

module clock_stopwatch_top #(
    parameter integer CLK_HZ = 50_000_000,
    parameter integer DEBOUNCE_CYCLES = 500_000,
    parameter integer INIT_YEAR = 2026,
    parameter integer INIT_MONTH = 11,
    parameter integer INIT_DAY = 9,
    parameter integer INIT_WEEKDAY = 1  // 1=Mon ... 7=Sun
)(
    input  wire       clk_50mhz,
    input  wire       btn_mode,
    input  wire       btn_start_stop,
    input  wire       btn_reset,
    output wire [7:0] seg_data,
    output wire [7:0] seg_com
);
    wire mode_pulse, start_pulse, reset_pulse;
    button_onepulse #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) u_mode
        (clk_50mhz, btn_mode, mode_pulse);
    button_onepulse #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) u_start
        (clk_50mhz, btn_start_stop, start_pulse);
    button_onepulse #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) u_reset
        (clk_50mhz, btn_reset, reset_pulse);

    reg [1:0] mode = 0; // 0=date, 1=time, 2=stopwatch
    always @(posedge clk_50mhz)
        if (mode_pulse) mode <= (mode == 2) ? 0 : mode + 1'b1;

    reg [31:0] sec_div = 0;
    reg tick_1hz = 0;
    always @(posedge clk_50mhz) begin
        tick_1hz <= 1'b0;
        if (sec_div == CLK_HZ-1) begin
            sec_div <= 0;
            tick_1hz <= 1'b1;
        end else sec_div <= sec_div + 1'b1;
    end

    reg [13:0] year = INIT_YEAR;
    reg [3:0] month = INIT_MONTH;
    reg [5:0] day = INIT_DAY;
    reg [2:0] weekday = INIT_WEEKDAY;
    reg [4:0] hour = 0;
    reg [5:0] minute = 0;
    reg [5:0] second = 0;

    function is_leap;
        input [13:0] y;
        begin is_leap = ((y % 400) == 0) || (((y % 4) == 0) && ((y % 100) != 0)); end
    endfunction
    function [5:0] month_days;
        input [13:0] y;
        input [3:0] m;
        begin
            case (m)
                4, 6, 9, 11: month_days = 30;
                2: month_days = is_leap(y) ? 29 : 28;
                default: month_days = 31;
            endcase
        end
    endfunction

    always @(posedge clk_50mhz) begin
        if (tick_1hz) begin
            if (second < 59) second <= second + 1'b1;
            else begin
                second <= 0;
                if (minute < 59) minute <= minute + 1'b1;
                else begin
                    minute <= 0;
                    if (hour < 23) hour <= hour + 1'b1;
                    else begin
                        hour <= 0;
                        weekday <= (weekday == 7) ? 1 : weekday + 1'b1;
                        if (day < month_days(year, month)) day <= day + 1'b1;
                        else begin
                            day <= 1;
                            if (month < 12) month <= month + 1'b1;
                            else begin month <= 1; year <= year + 1'b1; end
                        end
                    end
                end
            end
        end
    end

    localparam integer CS_DIV = (CLK_HZ < 100) ? 1 : CLK_HZ/100;
    reg [31:0] cs_div = 0;
    reg sw_running = 0;
    reg [6:0] sw_cs = 0;
    reg [5:0] sw_sec = 0;
    reg [6:0] sw_min = 0;
    always @(posedge clk_50mhz) begin
        if (start_pulse) sw_running <= ~sw_running;
        if (reset_pulse) begin
            sw_running <= 0; cs_div <= 0; sw_cs <= 0; sw_sec <= 0; sw_min <= 0;
        end else if (sw_running) begin
            if (cs_div == CS_DIV-1) begin
                cs_div <= 0;
                if (sw_cs < 99) sw_cs <= sw_cs + 1'b1;
                else begin
                    sw_cs <= 0;
                    if (sw_sec < 59) sw_sec <= sw_sec + 1'b1;
                    else begin sw_sec <= 0; sw_min <= (sw_min == 99) ? 0 : sw_min + 1'b1; end
                end
            end else cs_div <= cs_div + 1'b1;
        end
    end

    reg [31:0] digits;
    reg [7:0] blank_mask, dp_mask;
    always @* begin
        digits = 0; blank_mask = 0; dp_mask = 0;
        case (mode)
            0: begin // YYYYMMDD
                digits[3:0]=(year/1000)%10; digits[7:4]=(year/100)%10;
                digits[11:8]=(year/10)%10; digits[15:12]=year%10;
                digits[19:16]=month/10; digits[23:20]=month%10;
                digits[27:24]=day/10; digits[31:28]=day%10;
                dp_mask = 8'b00101000;
            end
            1: begin // weekday, HH:MM:SS
                digits[3:0]={1'b0,weekday}; digits[7:4]=0;
                digits[11:8]=hour/10; digits[15:12]=hour%10;
                digits[19:16]=minute/10; digits[23:20]=minute%10;
                digits[27:24]=second/10; digits[31:28]=second%10;
                blank_mask = 8'b00000010;
                dp_mask = 8'b00101000;
            end
            default: begin // MM:SS.CC
                digits[7:0]=0;
                digits[11:8]=sw_min/10; digits[15:12]=sw_min%10;
                digits[19:16]=sw_sec/10; digits[23:20]=sw_sec%10;
                digits[27:24]=sw_cs/10; digits[31:28]=sw_cs%10;
                blank_mask = 8'b00000011;
                dp_mask = 8'b00101000;
            end
        endcase
    end

    sevenseg_scan8 #(.CLK_HZ(CLK_HZ)) u_display(
        clk_50mhz, digits, blank_mask, dp_mask, seg_data, seg_com);
endmodule

module button_onepulse #(parameter integer STABLE_CYCLES=500_000)(
    input wire clk, input wire async_button, output reg pulse=0);
    reg sync0=0, sync1=0, stable=0, old_stable=0;
    reg [31:0] count=0;
    always @(posedge clk) begin
        sync0 <= async_button; sync1 <= sync0;
        if (sync1 == stable) count <= 0;
        else if (count == STABLE_CYCLES-1) begin stable <= sync1; count <= 0; end
        else count <= count + 1'b1;
        old_stable <= stable;
        pulse <= stable & ~old_stable;
    end
endmodule

module sevenseg_scan8 #(parameter integer CLK_HZ=50_000_000)(
    input wire clk, input wire [31:0] digits,
    input wire [7:0] blank_mask, input wire [7:0] dp_mask,
    output reg [7:0] seg_data=0, output reg [7:0] seg_com=8'hff);
    localparam integer SCAN_DIV = (CLK_HZ < 8000) ? 1 : CLK_HZ/8000;
    reg [31:0] divider=0;
    reg [2:0] index=0;
    reg [3:0] nibble;
    reg [7:0] pattern;
    always @(posedge clk) begin
        if (divider == SCAN_DIV-1) begin divider <= 0; index <= index + 1'b1; end
        else divider <= divider + 1'b1;
    end
    always @* begin
        nibble = digits >> (index*4);
        case (nibble)
            0: pattern=8'b11111100; 1: pattern=8'b01100000;
            2: pattern=8'b11011010; 3: pattern=8'b11110010;
            4: pattern=8'b01100110; 5: pattern=8'b10110110;
            6: pattern=8'b10111110; 7: pattern=8'b11100000;
            8: pattern=8'b11111110; 9: pattern=8'b11110110;
            default: pattern=0;
        endcase
        if (dp_mask[index]) pattern[0] = 1'b1;
        seg_data = blank_mask[index] ? 0 : pattern;
        // Board array select is active-low; logical index 0 is physical COM[7].
        seg_com = ~(8'h80 >> index);
    end
endmodule
