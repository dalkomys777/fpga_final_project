`timescale 1ns/1ps

// SPI mode 0 byte receiver.  The external SPI signals are synchronized into
// the 50 MHz FPGA clock domain before edge detection.
module spi_byte_rx_mode0 (
    input  wire       clk,
    input  wire       rst,
    input  wire       spi_sck,
    input  wire       spi_cs_n,
    input  wire       spi_mosi,
    output reg  [7:0] rx_data,
    output reg        rx_valid
);
    (* ASYNC_REG = "TRUE" *) reg [1:0] sck_sync  = 2'b00;
    (* ASYNC_REG = "TRUE" *) reg [1:0] cs_sync   = 2'b11;
    (* ASYNC_REG = "TRUE" *) reg [1:0] mosi_sync = 2'b00;

    reg       sck_previous = 1'b0;
    reg [7:0] shift        = 8'h00;
    reg [2:0] bit_count    = 3'd0;

    wire sck_rising = sck_sync[1] & ~sck_previous;

    always @(posedge clk) begin
        if (rst) begin
            sck_sync    <= 2'b00;
            cs_sync     <= 2'b11;
            mosi_sync   <= 2'b00;
            sck_previous <= 1'b0;
            shift       <= 8'h00;
            bit_count   <= 3'd0;
            rx_data     <= 8'h00;
            rx_valid    <= 1'b0;
        end else begin
            sck_sync     <= {sck_sync[0], spi_sck};
            cs_sync      <= {cs_sync[0], spi_cs_n};
            mosi_sync    <= {mosi_sync[0], spi_mosi};
            sck_previous <= sck_sync[1];
            rx_valid     <= 1'b0;

            if (cs_sync[1]) begin
                bit_count <= 3'd0;
            end else if (sck_rising) begin
                shift <= {shift[6:0], mosi_sync[1]};
                if (bit_count == 3'd7) begin
                    rx_data  <= {shift[6:0], mosi_sync[1]};
                    rx_valid <= 1'b1;
                    bit_count <= 3'd0;
                end else begin
                    bit_count <= bit_count + 1'b1;
                end
            end
        end
    end
endmodule

// Packet format (MSB first, one CS-low transaction):
//   A5 | sequence | sample[11:8] | sample[7:0] | XOR checksum
module sample_packet_decoder (
    input  wire        clk,
    input  wire        rst,
    input  wire [7:0]  rx_data,
    input  wire        rx_valid,
    output reg  [11:0] sample_data,
    output reg  [7:0]  sample_sequence,
    output reg         sample_valid,
    output reg         packet_error
);
    localparam [2:0] WAIT_SYNC = 3'd0;
    localparam [2:0] GET_SEQ   = 3'd1;
    localparam [2:0] GET_HIGH  = 3'd2;
    localparam [2:0] GET_LOW   = 3'd3;
    localparam [2:0] GET_CRC   = 3'd4;

    reg [2:0] state = WAIT_SYNC;
    reg [7:0] sequence_hold = 8'h00;
    reg [7:0] high_hold = 8'h00;
    reg [7:0] low_hold = 8'h00;
    reg [7:0] checksum = 8'h00;

    always @(posedge clk) begin
        if (rst) begin
            state           <= WAIT_SYNC;
            sequence_hold   <= 8'h00;
            high_hold       <= 8'h00;
            low_hold        <= 8'h00;
            checksum        <= 8'h00;
            sample_data     <= 12'h000;
            sample_sequence <= 8'h00;
            sample_valid    <= 1'b0;
            packet_error    <= 1'b0;
        end else begin
            sample_valid <= 1'b0;
            packet_error <= 1'b0;

            if (rx_valid) begin
                case (state)
                    WAIT_SYNC: begin
                        if (rx_data == 8'hA5) begin
                            checksum <= 8'hA5;
                            state <= GET_SEQ;
                        end
                    end
                    GET_SEQ: begin
                        sequence_hold <= rx_data;
                        checksum <= checksum ^ rx_data;
                        state <= GET_HIGH;
                    end
                    GET_HIGH: begin
                        high_hold <= rx_data;
                        checksum <= checksum ^ rx_data;
                        state <= GET_LOW;
                    end
                    GET_LOW: begin
                        low_hold <= rx_data;
                        checksum <= checksum ^ rx_data;
                        state <= GET_CRC;
                    end
                    GET_CRC: begin
                        if (rx_data == checksum) begin
                            sample_data     <= {high_hold[3:0], low_hold};
                            sample_sequence <= sequence_hold;
                            sample_valid    <= 1'b1;
                            state           <= WAIT_SYNC;
                        end else begin
                            packet_error <= 1'b1;
                            if (rx_data == 8'hA5) begin
                                checksum <= 8'hA5;
                                state <= GET_SEQ;
                            end else begin
                                state <= WAIT_SYNC;
                            end
                        end
                    end
                    default: state <= WAIT_SYNC;
                endcase
            end
        end
    end
endmodule
