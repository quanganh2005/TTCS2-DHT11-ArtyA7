`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/14/2026 02:00:20 AM
// Design Name: 
// Module Name: tb_bin2bcd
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


module tb_bin2bcd;
    reg clk = 0, rst = 1, start = 0;
    reg [15:0] bin = 0;
    wire busy, done;
    wire [19:0] bcd;

    bin2bcd dut(.clk(clk), .rst(rst), .start(start), .bin(bin),
                .busy(busy), .done(done), .bcd(bcd));

    always #5 clk = ~clk;

    integer fail = 0;
    reg [19:0] expv;
    reg [3:0] d4, d3, d2, d1, d0;

    task test(input [15:0] x);
        begin
            @(negedge clk) bin = x; start = 1;
            @(negedge clk) start = 0;
            @(posedge done);
            @(negedge clk);
            d4 = (x / 10000) % 10;
            d3 = (x / 1000) % 10;
            d2 = (x / 100) % 10;
            d1 = (x / 10) % 10;
            d0 = x % 10;
            expv = {d4, d3, d2, d1, d0};
            if (bcd === expv)
                $display("PASS  %0d -> %0h%0h%0h%0h%0h", x, bcd[19:16], bcd[15:12], bcd[11:8], bcd[7:4], bcd[3:0]);
            else begin
                $display("FAIL  %0d -> %h (can %h)", x, bcd, expv);
                fail = fail + 1;
            end
        end
    endtask

    initial begin
        #100 rst = 0;
        #100;
        test(0);
        test(5);
        test(9);
        test(10);
        test(28);
        test(60);
        test(99);
        test(100);
        test(255);
        test(1234);
        test(42);
        test(65535);
        if (fail == 0) $display("=== TAT CA TEST PASS ===");
        else           $display("=== CO %0d TEST FAIL ===", fail);
        $finish;
    end
endmodule
