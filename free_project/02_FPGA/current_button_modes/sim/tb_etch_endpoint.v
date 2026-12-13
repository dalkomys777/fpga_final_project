`timescale 1ns/1ps

module tb_etch_endpoint;
    reg clk = 1'b0;
    reg rst = 1'b1;
    reg clear_button = 1'b0;
    reg spi_sck = 1'b0;
    reg spi_cs_n = 1'b1;
    reg spi_mosi = 1'b0;
    reg [7:0] threshold_switch = 8'd100; // 100 << 4 = 1600
    wire [7:0] led;
    wire endpoint_out;
    integer errors = 0;
    reg [7:0] seq_num = 8'h00;

    always #10 clk = ~clk;

    etch_endpoint_top #(
        .DEBOUNCE_CYCLES(2),
        .AVG_LOG2(2),
        .CONFIRM_SAMPLES(3)
    ) dut (
        .clk_50mhz(clk), .rst_p(rst), .clear_button(clear_button), .average_button(1'b0), .robust_button(1'b0),
        .spi_sck(spi_sck), .spi_cs_n(spi_cs_n), .spi_mosi(spi_mosi),
        .threshold_switch(threshold_switch), .led(led), .endpoint_out(endpoint_out)
    );

    task spi_byte;
        input [7:0] value;
        integer bit_index;
        begin
            for (bit_index = 7; bit_index >= 0; bit_index = bit_index - 1) begin
                spi_mosi = value[bit_index];
                #200;
                spi_sck = 1'b1;
                #200;
                spi_sck = 1'b0;
                #200;
            end
        end
    endtask

    task send_packet;
        input [11:0] value;
        reg [7:0] high_byte;
        reg [7:0] low_byte;
        reg [7:0] crc;
        begin
            high_byte = {4'h0, value[11:8]};
            low_byte = value[7:0];
            crc = 8'hA5 ^ seq_num ^ high_byte ^ low_byte;
            spi_cs_n = 1'b0;
            #300;
            spi_byte(8'hA5);
            spi_byte(seq_num);
            spi_byte(high_byte);
            spi_byte(low_byte);
            spi_byte(crc);
            #300;
            spi_cs_n = 1'b1;
            #800;
            seq_num = seq_num + 1'b1;
        end
    endtask

    task send_bad_packet;
        input [11:0] value;
        begin
            spi_cs_n = 1'b0;
            #300;
            spi_byte(8'hA5);
            spi_byte(8'h77);
            spi_byte({4'h0, value[11:8]});
            spi_byte(value[7:0]);
            spi_byte(8'h00);
            #300;
            spi_cs_n = 1'b1;
            #800;
        end
    endtask

    task check_true;
        input condition;
        input [255:0] message;
        begin
            if (!condition) begin
                $display("FAIL: %0s", message);
                errors = errors + 1;
            end
        end
    endtask

    integer i;
    initial begin
        $dumpfile("wave.vcd");
        $dumpvars(0, tb_etch_endpoint);

        repeat (8) @(posedge clk);
        rst = 1'b0;
        repeat (8) @(posedge clk);

        send_bad_packet(12'd2500);
        check_true(dut.u_packet.sample_valid == 1'b0, "bad checksum must not create a sample");

        // Low light at startup must not create an endpoint until a strong
        // reflective baseline has first been observed.
        for (i = 0; i < 8; i = i + 1) send_packet(12'd1000);
        check_true(led[6] == 1'b0, "low startup must not acquire baseline");
        check_true(endpoint_out == 1'b0, "low startup must not trigger endpoint");

        for (i = 0; i < 6; i = i + 1) send_packet(12'd2400);
        check_true(led[6] == 1'b1, "high reflectance must acquire baseline");
        check_true(endpoint_out == 1'b0, "baseline alone must not trigger endpoint");

        // Four-sample average plus three consecutive low decisions requires
        // five low packets for this test configuration.
        for (i = 0; i < 5; i = i + 1) send_packet(12'd1000);
        check_true(endpoint_out == 1'b1, "falling reflectance must latch endpoint");
        check_true(led[7] == 1'b1, "LED7 must mirror endpoint latch");

        clear_button = 1'b1;
        repeat (8) @(posedge clk);
        clear_button = 1'b0;
        repeat (8) @(posedge clk);
        check_true(endpoint_out == 1'b0, "clear button must release endpoint latch");
        check_true(led[6] == 1'b0, "clear button must require a new baseline");

        if (errors == 0)
            $display("PASS: packet CRC, moving average, baseline guard, hysteresis endpoint, clear");
        else
            $fatal(1, "%0d checks failed", errors);
        $finish;
    end
endmodule
