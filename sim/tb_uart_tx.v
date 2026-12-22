`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/19/2026 05:38:31 PM
// Design Name: 
// Module Name: tb_uart_tx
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


`timescale 1ns/1ps
module tb_uart_tx;
    reg clk = 0, rst = 1, start = 0;
    reg [7:0] data = 8'h48;      // ch? 'H'
    wire tx, busy;

    uart_tx dut(.clk(clk), .rst(rst), .data(data), .start(start), .tx(tx), .busy(busy));

    always #5 clk = ~clk;        // 100 MHz

    initial begin
        #100 rst = 0;
        #100 start = 1;
        #10  start = 0;
        #150000;                 // ?? cho 10 bit (~87 us)
        $finish;
    end
endmodule
