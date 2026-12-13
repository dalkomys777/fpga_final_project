`timescale 1ns/1ps

// Power-of-two moving average followed by a falling-threshold endpoint
// detector.  A high-reflectance baseline must be observed before a low level
// can latch the endpoint, which prevents a startup false trigger.
module endpoint_detector #(
    parameter integer SAMPLE_WIDTH     = 12,
    parameter integer AVG_LOG2         = 4,
    parameter integer CONFIRM_SAMPLES  = 4,
    parameter integer DEFAULT_THRESHOLD = 12'd1600,
    parameter integer HYSTERESIS        = 12'd160
) (
    input  wire                    clk,
    input  wire                    rst,
    input  wire                    clear,
    input wire average_enable,
    input wire robust_enable,
    input  wire [SAMPLE_WIDTH-1:0] sample_data,
    input  wire                    sample_valid,
    input  wire [7:0]              threshold_switch,
    output reg  [SAMPLE_WIDTH-1:0] filtered_value,
    output reg                     filtered_valid,
    output reg                     baseline_seen,
    output reg                     endpoint_latched
);
    localparam integer WINDOW_SIZE = (1 << AVG_LOG2);
    localparam integer SUM_WIDTH = SAMPLE_WIDTH + AVG_LOG2;
    localparam integer CONFIRM_WIDTH = (CONFIRM_SAMPLES <= 2) ? 1 : $clog2(CONFIRM_SAMPLES);

    reg [SAMPLE_WIDTH-1:0] history [0:WINDOW_SIZE-1];
    reg [SUM_WIDTH-1:0] sum = {SUM_WIDTH{1'b0}};
    reg [AVG_LOG2-1:0] write_index = {AVG_LOG2{1'b0}};
    reg [AVG_LOG2:0] fill_count = {(AVG_LOG2+1){1'b0}};
    reg [CONFIRM_WIDTH-1:0] low_count = {CONFIRM_WIDTH{1'b0}};
    integer i;

    wire [SUM_WIDTH-1:0] sum_after_sample =
        sum - history[write_index] + sample_data;
    wire [SAMPLE_WIDTH-1:0] average_after_sample =
        sum_after_sample >> AVG_LOG2;

    wire [SAMPLE_WIDTH-1:0] selected_threshold =
        (threshold_switch == 8'h00) ? DEFAULT_THRESHOLD[SAMPLE_WIDTH-1:0]
                                    : {threshold_switch, 4'b0000};
    wire [SAMPLE_WIDTH-1:0] low_threshold =
        (selected_threshold > HYSTERESIS) ? selected_threshold - HYSTERESIS
                                          : {SAMPLE_WIDTH{1'b0}};

    wire [SAMPLE_WIDTH-1:0] decision_value = average_enable ? average_after_sample : sample_data;

    always @(posedge clk) begin
        if (rst || clear) begin
            sum              <= {SUM_WIDTH{1'b0}};
            write_index      <= {AVG_LOG2{1'b0}};
            fill_count       <= {(AVG_LOG2+1){1'b0}};
            low_count        <= {CONFIRM_WIDTH{1'b0}};
            filtered_value   <= {SAMPLE_WIDTH{1'b0}};
            filtered_valid   <= 1'b0;
            baseline_seen    <= 1'b0;
            endpoint_latched <= 1'b0;
            for (i = 0; i < WINDOW_SIZE; i = i + 1)
                history[i] <= {SAMPLE_WIDTH{1'b0}};
        end else begin
            filtered_valid <= 1'b0;

            if (clear) begin
                low_count        <= {CONFIRM_WIDTH{1'b0}};
                baseline_seen    <= 1'b0;
                endpoint_latched <= 1'b0;
            end

            else if (sample_valid) begin
                history[write_index] <= sample_data;
                sum <= sum_after_sample;
                write_index <= write_index + 1'b1;

                if (fill_count < WINDOW_SIZE)
                    fill_count <= fill_count + 1'b1;

                if (!average_enable || fill_count >= WINDOW_SIZE-1) begin
                    filtered_value <= decision_value;
                    filtered_valid <= 1'b1;

                    if (decision_value >= selected_threshold) begin
                        baseline_seen <= 1'b1;
                        low_count <= {CONFIRM_WIDTH{1'b0}};
                    end else if (baseline_seen && (robust_enable ? decision_value <= low_threshold : decision_value < selected_threshold)) begin
                        if (!endpoint_latched) begin
                            if (!robust_enable || low_count == CONFIRM_SAMPLES-1) begin
                                endpoint_latched <= 1'b1;
                                low_count <= low_count;
                            end else begin
                                low_count <= low_count + 1'b1;
                            end
                        end
                    end else begin
                        low_count <= {CONFIRM_WIDTH{1'b0}};
                    end
                end
            end
        end
    end
endmodule
