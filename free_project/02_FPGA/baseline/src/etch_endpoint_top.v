`timescale 1ns/1ps

module button_onepulse #(
    parameter integer STABLE_CYCLES = 1_000_000
) (
    input  wire clk,
    input  wire rst,
    input  wire button_async,
    output reg  pulse
);
    localparam integer COUNT_WIDTH = (STABLE_CYCLES <= 2) ? 1 : $clog2(STABLE_CYCLES);
    (* ASYNC_REG = "TRUE" *) reg [1:0] sync = 2'b00;
    reg stable = 1'b0;
    reg [COUNT_WIDTH-1:0] count = {COUNT_WIDTH{1'b0}};

    always @(posedge clk) begin
        if (rst) begin
            sync   <= 2'b00;
            stable <= 1'b0;
            count  <= {COUNT_WIDTH{1'b0}};
            pulse  <= 1'b0;
        end else begin
            sync <= {sync[0], button_async};
            pulse <= 1'b0;
            if (sync[1] == stable) begin
                count <= {COUNT_WIDTH{1'b0}};
            end else if (count == STABLE_CYCLES-1) begin
                stable <= sync[1];
                count <= {COUNT_WIDTH{1'b0}};
                if (sync[1]) pulse <= 1'b1;
            end else begin
                count <= count + 1'b1;
            end
        end
    end
endmodule

module etch_endpoint_top #(
    parameter integer DEBOUNCE_CYCLES = 1_000_000,
    parameter integer AVG_LOG2 = 4,
    parameter integer CONFIRM_SAMPLES = 4
) (
    input  wire       clk_50mhz,
    input  wire       rst_p,
    input  wire       clear_button,
    input  wire       spi_sck,
    input  wire       spi_cs_n,
    input  wire       spi_mosi,
    input  wire [7:0] threshold_switch,
    output wire [7:0] led,
    output wire       endpoint_out
);
    wire [7:0] rx_data;
    wire rx_valid;
    wire [11:0] sample_data;
    wire [7:0] sample_sequence;
    wire sample_valid;
    wire packet_error;
    wire clear_pulse;
    wire [11:0] filtered_value;
    wire filtered_valid;
    wire baseline_seen;
    wire endpoint_latched;

    button_onepulse #(.STABLE_CYCLES(DEBOUNCE_CYCLES)) u_clear (
        .clk(clk_50mhz), .rst(rst_p), .button_async(clear_button), .pulse(clear_pulse)
    );

    spi_byte_rx_mode0 u_spi (
        .clk(clk_50mhz), .rst(rst_p),
        .spi_sck(spi_sck), .spi_cs_n(spi_cs_n), .spi_mosi(spi_mosi),
        .rx_data(rx_data), .rx_valid(rx_valid)
    );

    sample_packet_decoder u_packet (
        .clk(clk_50mhz), .rst(rst_p), .rx_data(rx_data), .rx_valid(rx_valid),
        .sample_data(sample_data), .sample_sequence(sample_sequence),
        .sample_valid(sample_valid), .packet_error(packet_error)
    );

    endpoint_detector #(
        .AVG_LOG2(AVG_LOG2), .CONFIRM_SAMPLES(CONFIRM_SAMPLES)
    ) u_detector (
        .clk(clk_50mhz), .rst(rst_p), .clear(clear_pulse),
        .sample_data(sample_data), .sample_valid(sample_valid),
        .threshold_switch(threshold_switch),
        .filtered_value(filtered_value), .filtered_valid(filtered_valid),
        .baseline_seen(baseline_seen), .endpoint_latched(endpoint_latched)
    );

    // LED7 is the endpoint latch. LED6 is baseline-acquired. LED5..0 show
    // the upper six bits of the filtered optical level.
    assign led = {endpoint_latched, baseline_seen, filtered_value[11:6]};
    assign endpoint_out = endpoint_latched;

    wire unused_ok = &{1'b0, sample_sequence, packet_error, filtered_valid};
endmodule
