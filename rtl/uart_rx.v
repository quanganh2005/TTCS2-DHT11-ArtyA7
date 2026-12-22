`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/21/2026 02:51:49 PM
// Design Name: 
// Module Name: uart_rx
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


module uart_rx #(
    parameter CLK_FREQ = 100_000_000,
    parameter BAUD     = 115200
)(
    input        clk,
    input        rst,
    input        rx,
    output reg [7:0] data  = 0,
    output reg       valid = 0
);
    localparam CLKS = CLK_FREQ / BAUD;
    localparam HALF = CLKS / 2;

    reg r0 = 1, r1 = 1;
    always @(posedge clk) begin r0 <= rx; r1 <= r0; end

    localparam IDLE = 2'd0, START = 2'd1, DATA = 2'd2, STOP = 2'd3;
    reg [1:0]  state = IDLE;
    reg [15:0] cnt   = 0;
    reg [2:0]  idx   = 0;
    reg [7:0]  sh    = 0;

    always @(posedge clk) begin
        valid <= 0;
        if (rst) begin
            state <= IDLE; cnt <= 0; idx <= 0;
        end else begin
            case (state)
                IDLE: begin
                    cnt <= 0; idx <= 0;
                    if (!r1) state <= START;
                end
                START: begin
                    if (cnt == HALF-1) begin
                        cnt <= 0;
                        if (!r1) state <= DATA;
                        else     state <= IDLE;
                    end else cnt <= cnt + 1;
                end
                DATA: begin
                    if (cnt == CLKS-1) begin
                        cnt <= 0;
                        sh  <= {r1, sh[7:1]};
                        if (idx == 7) state <= STOP;
                        else idx <= idx + 1;
                    end else cnt <= cnt + 1;
                end
                STOP: begin
                    if (cnt == CLKS-1) begin
                        cnt <= 0; state <= IDLE;
                        if (r1) begin data <= sh; valid <= 1; end
                    end else cnt <= cnt + 1;
                end
            endcase
        end
    end
endmodule
