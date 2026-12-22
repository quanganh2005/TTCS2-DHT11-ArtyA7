`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/21/2026 02:52:50 PM
// Design Name: 
// Module Name: bin2bcd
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


module bin2bcd(
    input         clk,
    input         rst,
    input         start,
    input  [15:0] bin,
    output reg    busy = 0,
    output reg    done = 0,
    output [19:0] bcd
);
    reg [15:0] sh  = 0;
    reg [19:0] r   = 0;
    reg [4:0]  cnt = 0;
    assign bcd = r;

    function [19:0] adj3;
        input [19:0] v;
        integer i;
        reg [19:0] t;
        begin
            t = v;
            for (i = 0; i < 5; i = i + 1)
                if (v[4*i +: 4] >= 4'd5)
                    t[4*i +: 4] = v[4*i +: 4] + 4'd3;
            adj3 = t;
        end
    endfunction

    always @(posedge clk) begin
        done <= 0;
        if (rst) begin
            busy <= 0; cnt <= 0;
        end else if (!busy) begin
            if (start) begin
                busy <= 1; sh <= bin; r <= 0; cnt <= 0;
            end
        end else begin
            {r, sh} <= {adj3(r), sh} << 1;
            cnt <= cnt + 1;
            if (cnt == 15) begin busy <= 0; done <= 1; end
        end
    end
endmodule
