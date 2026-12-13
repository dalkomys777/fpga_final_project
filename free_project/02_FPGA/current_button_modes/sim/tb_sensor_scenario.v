`timescale 1ns/1ps
module tb_sensor_scenario;
reg clk=0, rst=1, clear=0, valid=0;
reg [11:0] data=0;
wire [11:0] filtered;
wire fv, baseline, endpoint;
integer n, first_detection=-1;
always #10 clk=~clk;
endpoint_detector dut(clk,rst,clear,1'b1,1'b1,data,valid,8'd0,filtered,fv,baseline,endpoint);
task sample;
input integer value;
begin
 @(negedge clk); data=value; valid=1;
 @(negedge clk); valid=0;
 @(negedge clk);
end
endtask
initial begin
 repeat(4) @(negedge clk); rst=0;
 for(n=0;n<2300;n=n+1) begin
  if(n<500) sample(500);
  else if(n<750) sample(2500);
  else if(n<754) sample(500);
  else if(n<1000) sample(2500);
  else if(n<1250) sample((n%2)?1700:1300);
  else if(n<1500) sample(2500);
  else if(n<1800) sample(2500-((n-1500)*2000)/299);
  else if(n<2000) sample(500);
  else if(n<2250) sample(2500);
  else sample(500);
  if(n<500 && (baseline!==0 || endpoint!==0)) $fatal(1,"startup guard n=%0d",n);
  if(n>=520 && baseline!==1) $fatal(1,"missing baseline");
  if(n<1500 && endpoint!==0) $fatal(1,"false endpoint during dip/noise n=%0d",n);
  if(endpoint===1 && first_detection<0) first_detection=n;
  if(n>=1800 && endpoint!==1) $fatal(1,"missing/lost endpoint n=%0d",n);
 end
 if(first_detection<1500 || first_detection>=1800) $fatal(1,"invalid detection time");
 @(negedge clk); clear=1;
 @(negedge clk); clear=0;
 repeat(30) sample(500);
 if(endpoint!==0 || baseline!==0) $fatal(1,"clear/rearm failed");
 $display("PASS default 16-sample average / 4 confirmations: startup, dip, noise, ramp, latch, clear; detection sample=%0d nominal seconds=%f",first_detection,(first_detection+1)*0.02);
 $finish;
end
endmodule
