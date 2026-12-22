`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 05:15:33 PM
// Design Name: 
// Module Name: top
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module top #(
    parameter SEC_CLKS = 100_000_000,
    parameter T_START  = 20_000
)(
    input        clk,
    input        btn0,
    input  [3:0] sw,
    input        uart_rx_pin,
    output       uart_tx_pin,
    inout        dht_data,
    output [3:0] led
);
    wire rst = btn0;

    wire [7:0] rx_data;
    wire       rx_valid;
    uart_rx u_rx(.clk(clk), .rst(rst), .rx(uart_rx_pin),
                 .data(rx_data), .valid(rx_valid));

    wire       tx_busy, tx_start;
    wire [7:0] tx_data;
    uart_tx u_tx(.clk(clk), .rst(rst), .data(tx_data), .start(tx_start),
                 .tx(uart_tx_pin), .busy(tx_busy));

    reg        dht_start = 0;
    wire       dht_done;
    wire [1:0] dht_err;
    wire [7:0] dht_temp, dht_humi;
    dht11_reader #(.T_START(T_START)) u_dht(.clk(clk), .rst(rst), .start(dht_start), .dht_data(dht_data),
                       .done(dht_done), .err_code(dht_err),
                       .temp(dht_temp), .humi(dht_humi));

    reg        frame_start = 0;
    reg [15:0] seq    = 0;
    reg [7:0]  temp_r = 0, humi_r = 0;
    reg [1:0]  st_r   = 0;
    frame_tx u_frame(.clk(clk), .rst(rst), .start(frame_start),
                     .seq(seq), .temp(temp_r), .humi(humi_r), .st(st_r),
                     .tx_start(tx_start), .tx_data(tx_data), .tx_busy(tx_busy),
                     .busy());

    reg [26:0] tick_cnt = 0;
    wire sec_tick = (tick_cnt == SEC_CLKS - 1);
    always @(posedge clk)
        tick_cnt <= (rst || sec_tick) ? 27'd0 : tick_cnt + 27'd1;

    reg       run      = 1;
    reg [3:0] period   = 4'd2;
    reg [3:0] sec_cnt  = 0;
    reg       wait_dht = 0;
    reg       have     = 0;

    always @(posedge clk) begin
        dht_start   <= 0;
        frame_start <= 0;
        if (rst) begin
            run <= 1; period <= 2; sec_cnt <= 0; wait_dht <= 0;
            seq <= 0; temp_r <= 0; humi_r <= 0; st_r <= 0; have <= 0;
        end else begin
            if (frame_start) seq <= seq + 1;

            if (rx_valid) begin
                case (rx_data)
                    "S", "s": run <= ~run;
                    "R", "r": seq <= 0;
                    "1": period <= 4'd2;
                    "2": period <= 4'd4;
                    "3": period <= 4'd10;
                    default: ;
                endcase
            end

            if (sec_tick && run && !wait_dht) begin
                if (sec_cnt + 4'd1 >= period) begin
                    sec_cnt <= 0; dht_start <= 1; wait_dht <= 1;
                end else sec_cnt <= sec_cnt + 4'd1;
            end

            if (dht_done) begin
                wait_dht <= 0;
                if (dht_err == 2'd0) begin
                    temp_r <= dht_temp; humi_r <= dht_humi;
                end
                st_r <= dht_err;
                have <= 1;
                frame_start <= 1;
            end
        end
    end

    wire [7:0] thresh = 8'd20 + {4'd0, sw};
    wire alarm = have && (temp_r >= thresh);

    assign led = {run, alarm, have && (st_r != 2'd0), have && (st_r == 2'd0)};
endmodule
