`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 05:35:23 PM
// Design Name: 
// Module Name: uart_tx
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


module uart_tx #(
    parameter CLK_FREQ = 100_000_000,
    parameter BAUD     = 115200
)(
    input        clk,
    input        rst,
    input  [7:0] data,
    input        start,     // xung 1 chu k? ?? b?t ??u g?i
    output reg   tx = 1,
    output reg   busy = 0
);
    localparam CLKS = CLK_FREQ / BAUD;   // 868
    localparam IDLE = 2'd0, START = 2'd1, DATA = 2'd2, STOP = 2'd3;

    reg [1:0]  state   = IDLE;
    reg [15:0] clk_cnt = 0;
    reg [2:0]  bit_idx = 0;
    reg [7:0]  shreg   = 0;

    always @(posedge clk) begin
        if (rst) begin
            state <= IDLE; tx <= 1; busy <= 0; clk_cnt <= 0; bit_idx <= 0;
        end else begin
            case (state)
                IDLE: begin
                    tx <= 1; busy <= 0; clk_cnt <= 0; bit_idx <= 0;
                    if (start) begin
                        shreg <= data; busy <= 1; state <= START;
                    end
                end
                START: begin
                    tx <= 0;
                    if (clk_cnt == CLKS-1) begin clk_cnt <= 0; state <= DATA; end
                    else clk_cnt <= clk_cnt + 1;
                end
                DATA: begin
                    tx <= shreg[bit_idx];
                    if (clk_cnt == CLKS-1) begin
                        clk_cnt <= 0;
                        if (bit_idx == 7) state <= STOP;
                        else bit_idx <= bit_idx + 1;
                    end else clk_cnt <= clk_cnt + 1;
                end
                STOP: begin
                    tx <= 1;
                    if (clk_cnt == CLKS-1) begin clk_cnt <= 0; state <= IDLE; end
                    else clk_cnt <= clk_cnt + 1;
                end
            endcase
        end
    end
endmodule
