`timescale 1ns / 1ps

module tb_UART_top;

    // Parameters
    parameter CLK_FREQ  = 50000000;
    parameter BAUD_RATE = 9600;
    parameter PARITY    = 0; // 0=None, 1=Even, 2=Odd

    // Testbench Signals
    reg         clk;
    reg         rst;
    reg         tx_start;
    reg  [7:0]  data_in;
    wire [7:0]  data_out;
    wire        done;
    wire        tx_out;

    // DUT Instance
    UART_top #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE),
        .PARITY(PARITY)
    ) DUT (
        .clk(clk),
        .rst(rst),
        .tx_start(tx_start),
        .data_in(data_in),
        .data_out(data_out),
        .done(done),
        .tx_out(tx_out)
    );

    // 50 MHz Clock
    initial clk = 0;
    always #10 clk = ~clk;

    // Main Test Process
    initial begin
        $dumpfile("uart_top_tb.vcd");
        $dumpvars(0, tb_UART_top);

        rst      = 1;
        tx_start = 0;
        data_in  = 8'h00;

        #200;
        rst = 0;

        send_byte(8'h55);  // 01010101
        send_byte(8'hA3);  // 10100011
        send_byte(8'hF0);  // 11110000
        send_byte("A");    // ASCII test
        send_byte("Z");

        #200000;
        $display("\nSimulation Completed Successfully!");
        $finish;
    end

    // Task to send one byte and check result
    task send_byte(input [7:0] tx_data);
        begin
            @(posedge clk);
            data_in  = tx_data;
            tx_start = 1'b1;

            @(posedge clk);
            tx_start = 1'b0;

            wait(done);

            if(data_out == tx_data)
                $display("[%0t ns] PASS: Sent=%h  Received=%h",
                          $time, tx_data, data_out);
            else
                $display("[%0t ns] FAIL: Sent=%h  Received=%h",
                          $time, tx_data, data_out);

            // wait for UART to become free before next data
            #120000;
        end
    endtask

endmodule
