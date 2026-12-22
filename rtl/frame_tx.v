`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/21/2026 02:53:11 PM
// Design Name: 
// Module Name: frame_tx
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


module frame_tx(
    input         clk,
    input         rst,
    input         start,
    input  [15:0] seq,
    input  [7:0]  temp,
    input  [7:0]  humi,
    input  [1:0]  st,
    output reg        tx_start = 0,
    output reg [7:0]  tx_data  = 0,
    input             tx_busy,
    output reg        busy     = 0
);
    reg  [15:0] bin = 0;
    reg         b_start = 0;
    wire        b_done;
    wire [19:0] bcd;
    bin2bcd u_b2b(.clk(clk), .rst(rst), .start(b_start), .bin(bin),
                  .busy(), .done(b_done), .bcd(bcd));

    reg [15:0] r_seq = 0;
    reg [7:0]  r_temp = 0, r_humi = 0;
    reg [1:0]  r_st = 0;
    reg [19:0] d_seq = 0;
    reg [11:0] d_t = 0, d_h = 0;

    function [7:0] ch_at;
        input [4:0] i;
        begin
            case (i)
                0:  ch_at = 8'h30 + d_seq[19:16];
                1:  ch_at = 8'h30 + d_seq[15:12];
                2:  ch_at = 8'h30 + d_seq[11:8];
                3:  ch_at = 8'h30 + d_seq[7:4];
                4:  ch_at = 8'h30 + d_seq[3:0];
                5:  ch_at = 8'h2C;
                6:  ch_at = 8'h30 + d_t[11:8];
                7:  ch_at = 8'h30 + d_t[7:4];
                8:  ch_at = 8'h30 + d_t[3:0];
                9:  ch_at = 8'h2C;
                10: ch_at = 8'h30 + d_h[11:8];
                11: ch_at = 8'h30 + d_h[7:4];
                12: ch_at = 8'h30 + d_h[3:0];
                13: ch_at = 8'h2C;
                14: ch_at = 8'h30 + r_st;
                15: ch_at = 8'h0D;
                default: ch_at = 8'h0A;
            endcase
        end
    endfunction

    localparam IDLE = 0, CV_GO = 1, CV_WAIT = 2, SEND = 3, W1 = 4, W2 = 5;
    reg [2:0] state = IDLE;
    reg [1:0] cv  = 0;
    reg [4:0] idx = 0;

    always @(posedge clk) begin
        tx_start <= 0; b_start <= 0;
        if (rst) begin
            state <= IDLE; busy <= 0;
        end else begin
            case (state)
                IDLE: if (start) begin
                    r_seq <= seq; r_temp <= temp; r_humi <= humi; r_st <= st;
                    busy <= 1; cv <= 0; state <= CV_GO;
                end
                CV_GO: begin
                    case (cv)
                        0: bin <= r_seq;
                        1: bin <= {8'd0, r_temp};
                        default: bin <= {8'd0, r_humi};
                    endcase
                    b_start <= 1; state <= CV_WAIT;
                end
                CV_WAIT: if (b_done) begin
                    case (cv)
                        0: d_seq <= bcd;
                        1: d_t   <= bcd[11:0];
                        default: d_h <= bcd[11:0];
                    endcase
                    if (cv == 2) begin idx <= 0; state <= SEND; end
                    else begin cv <= cv + 1; state <= CV_GO; end
                end
                SEND: if (!tx_busy) begin
                    tx_data <= ch_at(idx); tx_start <= 1; state <= W1;
                end
                W1: state <= W2;
                W2: if (!tx_busy) begin
                    if (idx == 16) begin busy <= 0; state <= IDLE; end
                    else begin idx <= idx + 1; state <= SEND; end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
