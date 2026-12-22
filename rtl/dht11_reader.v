`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/21/2026 02:52:28 PM
// Design Name: 
// Module Name: dht11_reader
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


module dht11_reader #(
    parameter T_START = 20_000
)(
    input        clk,
    input        rst,
    input        start,
    inout        dht_data,
    output reg        done     = 0,
    output reg [1:0]  err_code = 0,
    output reg [7:0]  temp     = 0,
    output reg [7:0]  humi     = 0
);
    reg oe = 0;
    assign dht_data = oe ? 1'b0 : 1'bz;

    reg d0 = 1, d1 = 1;
    always @(posedge clk) begin d0 <= dht_data; d1 <= d0; end

    reg [6:0] c = 0;
    wire tick = (c == 99);
    always @(posedge clk) c <= tick ? 7'd0 : c + 7'd1;

    localparam S_IDLE = 0, S_START = 1, S_REL = 2, S_RESP_L = 3,
               S_RESP_H = 4, S_BIT_L = 5, S_BIT_H = 6, S_DONE = 7;

    reg [2:0]  state = S_IDLE;
    reg [15:0] t     = 0;
    reg [5:0]  nbit  = 0;
    reg [39:0] sh    = 0;

    wire [7:0] sum = sh[39:32] + sh[31:24] + sh[23:16] + sh[15:8];

    always @(posedge clk) begin
        done <= 0;
        if (tick) t <= t + 1;

        if (rst) begin
            state <= S_IDLE; t <= 0; oe <= 0;
        end else case (state)
            S_IDLE: begin
                oe <= 0; t <= 0;
                if (start) begin oe <= 1; state <= S_START; end
            end
            S_START: if (tick && t >= T_START) begin
                oe <= 0; t <= 0; state <= S_REL;
            end
            S_REL: begin
                if (!d1 && t >= 5) begin t <= 0; state <= S_RESP_L; end
                else if (t > 200) begin err_code <= 1; done <= 1; state <= S_IDLE; end
            end
            S_RESP_L: begin
                if (d1) begin t <= 0; state <= S_RESP_H; end
                else if (t > 200) begin err_code <= 1; done <= 1; state <= S_IDLE; end
            end
            S_RESP_H: begin
                if (!d1) begin t <= 0; nbit <= 0; state <= S_BIT_L; end
                else if (t > 200) begin err_code <= 1; done <= 1; state <= S_IDLE; end
            end
            S_BIT_L: begin
                if (d1) begin t <= 0; state <= S_BIT_H; end
                else if (t > 100) begin err_code <= 1; done <= 1; state <= S_IDLE; end
            end
            S_BIT_H: begin
                if (!d1) begin
                    sh <= {sh[38:0], (t > 40)};
                    t <= 0;
                    if (nbit == 39) state <= S_DONE;
                    else begin nbit <= nbit + 1; state <= S_BIT_L; end
                end else if (t > 150) begin err_code <= 1; done <= 1; state <= S_IDLE; end
            end
            S_DONE: begin
                if (sum == sh[7:0]) begin
                    humi <= sh[39:32];
                    temp <= sh[23:16];
                    err_code <= 0;
                end else err_code <= 2;
                done <= 1;
                state <= S_IDLE;
            end
        endcase
    end
endmodule
