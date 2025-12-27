module baud_gen #(
    parameter CLK_FREQ = 50000000,
    parameter BAUD_RATE = 9600
)(
    input wire clk,
    input wire rst,
    output reg baud_tick
);

    localparam integer BAUD_DIV = CLK_FREQ / BAUD_RATE;
    reg [31:0] counter;

    always @(posedge clk or posedge rst) begin
        if(rst) begin
            counter <= 0;
            baud_tick <= 0;
        end else begin
            if(counter == BAUD_DIV-1) begin
                counter <= 0;
                baud_tick <= 1;
            end else begin
                counter <= counter + 1;
                baud_tick <= 0;
            end
        end
    end
endmodule
module uart_tx #(
    parameter PARITY = 0  // 0=NONE, 1=EVEN, 2=ODD
)(
    input  wire clk,
    input  wire rst,
    input  wire tick,
    input  wire tx_start,
    input  wire [7:0] data,
    output reg  tx,
    output reg  busy
);

    localparam IDLE  = 3'd0;
    localparam START = 3'd1;
    localparam DATA  = 3'd2;
    localparam PAR   = 3'd3;
    localparam STOP  = 3'd4;

    reg [2:0] state;
    reg [2:0] bit_cnt;
    reg parity_bit;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE;
            tx <= 1'b1;
            busy <= 0;
            bit_cnt <= 0;
            parity_bit <= 0;
        end else begin
            case(state)
                IDLE: begin
                    tx <= 1'b1;
                    busy <= 0;
                    if(tx_start) begin
                        busy <= 1;
                        bit_cnt <= 0;
                        parity_bit <= ^data;     // raw XOR
                        state <= START;
                    end
                end

                START: if(tick) begin
                    tx <= 1'b0;
                    state <= DATA;
                end

                DATA: if(tick) begin
                    tx <= data[bit_cnt];
                    bit_cnt <= bit_cnt + 1;
                    if(bit_cnt == 7)
                        state <= (PARITY == 0) ? STOP : PAR;
                end

                PAR: if(tick) begin
                    case(PARITY)
                        1: tx <= ~parity_bit;   // EVEN
                        2: tx <=  parity_bit;   // ODD
                    endcase
                    state <= STOP;
                end

                STOP: if(tick) begin
                    tx <= 1'b1;
                    state <= IDLE;
                end
            endcase
        end
    end
endmodule
module uart_rx #(
    parameter PARITY = 0  // 0=NONE, 1=EVEN, 2=ODD
)(
    input  wire clk,
    input  wire rst,
    input  wire tick,
    input  wire rx,
    output reg  [7:0] data,
    output reg  done,
    output reg  parity_error
);

    localparam IDLE  = 3'd0;
    localparam START = 3'd1;
    localparam DATA  = 3'd2;
    localparam PAR   = 3'd3;
    localparam STOP  = 3'd4;

    reg [2:0] state;
    reg [2:0] bit_cnt;
    reg [7:0] data_buf;
    reg parity_bit;
    reg calc_par;

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            state <= IDLE;
            data <= 0;
            done <= 0;
            parity_error <= 0;
            bit_cnt <= 0;
        end else begin
            done <= 0;

            case(state)
                IDLE: begin
                    if(rx == 0) begin
                        calc_par <= 0;
                        bit_cnt <= 0;
                        parity_error <= 0;
                        state <= START;
                    end
                end

                START: if(tick) state <= DATA;

                DATA: if(tick) begin
                    data_buf[bit_cnt] <= rx;
                    calc_par <= calc_par ^ rx;
                    bit_cnt <= bit_cnt + 1;
                    if(bit_cnt == 7)
                        state <= (PARITY == 0) ? STOP : PAR;
                end

                PAR: if(tick) begin
                    parity_bit <= rx;
                    case(PARITY)
                        1: parity_error <= (parity_bit != ~calc_par); // EVEN
                        2: parity_error <= (parity_bit !=  calc_par); // ODD
                    endcase
                    state <= STOP;
                end

                STOP: if(tick) begin
                    data <= data_buf;
                    done <= 1'b1;
                    state <= IDLE;
                end
            endcase
        end
    end
endmodule
module UART_top #(
    parameter CLK_FREQ  = 50000000,
    parameter BAUD_RATE = 9600,
    parameter PARITY    = 0      // 0=None, 1=Even, 2=Odd
)(
    input  wire        clk,
    input  wire        rst,
    input  wire        tx_start,
    input  wire [7:0]  data_in,
    output wire [7:0]  data_out,
    output wire        done,
    output wire        tx_out     // TX pin for external UART
);

    wire baud_tick;
    wire tx_line;
    wire parity_error;

    /* Baud Generator */
    baud_gen #(
        .CLK_FREQ(CLK_FREQ),
        .BAUD_RATE(BAUD_RATE)
    ) BAUD (
        .clk(clk),
        .rst(rst),
        .baud_tick(baud_tick)
    );

    /* UART Transmitter */
    uart_tx #(
        .PARITY(PARITY)
    ) TX (
        .clk(clk),
        .rst(rst),
        .tick(baud_tick),
        .tx_start(tx_start),
        .data(data_in),
        .tx(tx_line),
        .busy()  // not required externally
    );

    /* UART Receiver */
    uart_rx #(
        .PARITY(PARITY)
    ) RX (
        .clk(clk),
        .rst(rst),
        .tick(baud_tick),
        .rx(tx_line),   // Loopback
        .data(data_out),
        .done(done),
        .parity_error() // not displayed outside for now
    );

    assign tx_out = tx_line;  // external TX pin if required

endmodule

