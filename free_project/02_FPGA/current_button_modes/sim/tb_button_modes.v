`timescale 1ns/1ps
module tb_button_modes;
reg clk=0,rst=1,clear=0,a=0,b=0;
wire [7:0] led; wire ep;
always #10 clk=~clk;
etch_endpoint_top #(.DEBOUNCE_CYCLES(3)) dut(.clk_50mhz(clk),.rst_p(rst),.clear_button(clear),.average_button(a),.robust_button(b),.spi_sck(1'b0),.spi_cs_n(1'b1),.spi_mosi(1'b0),.threshold_switch(8'd18),.led(led),.endpoint_out(ep));
reg dr=1,dc=0,av=1,rob=1,valid=0;
reg [11:0] data=0;
wire [11:0] filtered; wire fv,base,det;
endpoint_detector d(.clk(clk),.rst(dr),.clear(dc),.average_enable(av),.robust_enable(rob),.sample_data(data),.sample_valid(valid),.threshold_switch(8'd18),.filtered_value(filtered),.filtered_valid(fv),.baseline_seen(base),.endpoint_latched(det));
task sample(input integer x); begin @(negedge clk);data=x;valid=1;@(negedge clk);valid=0;@(negedge clk);end endtask
task reset_d; begin dc=1;repeat(2)@(negedge clk);dc=0;end endtask
integer i,j;
initial begin
 repeat(4)@(negedge clk);rst=0;dr=0;
 if(led[5:4]!==2'b11)$fatal(1,"default modes");
 // A short bounce must not toggle; a held press toggles exactly once.
 a=1;@(negedge clk);a=0;repeat(10)@(negedge clk);
 if(led[5:4]!==2'b11)$fatal(1,"bounce");
 a=1;repeat(20)@(negedge clk);
 if(led[5:4]!==2'b01)$fatal(1,"average press/hold");
 a=0;repeat(10)@(negedge clk);b=1;repeat(20)@(negedge clk);
 if(led[5:4]!==0)$fatal(1,"robust press");
 b=0;repeat(10)@(negedge clk);clear=1;repeat(20)@(negedge clk);
 if(led[5:4]!==0)$fatal(1,"clear must preserve mode");
 clear=0;rst=1;repeat(3)@(negedge clk);rst=0;
 if(led[5:4]!==3)$fatal(1,"reset restores modes");
 for(j=0;j<4;j=j+1)begin
 av=j[1];rob=j[0];reset_d;
 repeat(20)sample(50);if(det||base)$fatal(1,"startup guard mode %0d",j);
 repeat(20)sample(400);if(!base)$fatal(1,"baseline mode %0d",j);
 sample(50);if(!av&&!rob&&!det)$fatal(1,"raw single response");
 if(rob&&det)$fatal(1,"single spike robust");
 repeat(25)sample(50);if(!det)$fatal(1,"step response mode %0d",j);
 reset_d;if(det||base||filtered)$fatal(1,"clear state mode %0d",j);
 end
 av=0;rob=1;reset_d;sample(400);repeat(10)sample(200);
 if(det)$fatal(1,"hysteresis middle band");
 sample(100);sample(100);sample(200);sample(100);sample(100);sample(100);
 if(det)$fatal(1,"consecutive restart");sample(100);if(!det)$fatal(1,"four samples");
 $display("PASS four modes, startup, transient, hysteresis, consecutive, reset, debounce/hold");$finish;
end
initial begin #1000000;$fatal(1,"timeout");end
endmodule
