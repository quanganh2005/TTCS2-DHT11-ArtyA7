`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/14/2026 02:03:05 AM
// Design Name: 
// Module Name: tb_dht11_reader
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


module tb_dht11_reader;

    reg clk = 0, rst = 1, start = 0;
    wire dht_data;
    wire done;
    wire [1:0] err_code;
    wire [7:0] temp, humi;
    pullup(dht_data);

    dht11_reader #(.T_START(200)) dut (
        .clk(clk), .rst(rst), .start(start), .dht_data(dht_data),
        .done(done), .err_code(err_code), .temp(temp), .humi(humi)
    );

    always #5 clk = ~clk;

    reg model_oe = 0;
    assign dht_data = model_oe ? 1'b0 : 1'bz;

    reg [1:0]  mode  = 0;
    reg [39:0] frame = 0;

    task send_bit(input b);
        begin
            model_oe = 1; #50_000;
            model_oe = 0; #(b ? 70_000 : 26_000);
        end
    endtask

    task send_frame(input [39:0] f);
        integer i;
        begin
            #30_000;
            model_oe = 1; #80_000;
            model_oe = 0; #80_000;
            for (i = 39; i >= 0; i = i - 1) send_bit(f[i]);
            model_oe = 1; #50_000;
            model_oe = 0;
        end
    endtask

    always begin
        @(negedge dht_data);
        @(posedge dht_data);
        if (mode != 1) send_frame(frame);
    end

    integer fail = 0;

    task do_read;
        begin
            @(negedge clk) start = 1;
            @(negedge clk) start = 0;
            @(posedge done);
            #100_000;
        end
    endtask

    task check(input [1:0] exp_err, input [7:0] exp_t, input [7:0] exp_h);
        begin
            if (err_code === exp_err && temp === exp_t && humi === exp_h)
                $display("      PASS: err=%0d  T=%0d  H=%0d", err_code, temp, humi);
            else begin
                $display("      FAIL: err=%0d (can %0d)  T=%0d (can %0d)  H=%0d (can %0d)",
                         err_code, exp_err, temp, exp_t, humi, exp_h);
                fail = fail + 1;
            end
        end
    endtask

    initial begin
        #100 rst = 0;
        #1000;

        $display("Test 1: doc tot, T=28 H=60");
        mode = 0; frame = {8'd60, 8'd0, 8'd28, 8'd0, 8'h58};
        do_read;
        check(2'd0, 8'd28, 8'd60);

        $display("Test 2: khong phan hoi (timeout), phai giu gia tri cu");
        mode = 1;
        do_read;
        check(2'd1, 8'd28, 8'd60);

        $display("Test 3: sai checksum, phai giu gia tri cu");
        mode = 0; frame = {8'd60, 8'd0, 8'd28, 8'd0, 8'h00};
        do_read;
        check(2'd2, 8'd28, 8'd60);

        $display("Test 4: doc tot lai, T=30 H=65");
        mode = 0; frame = {8'd65, 8'd0, 8'd30, 8'd0, 8'h5F};
        do_read;
        check(2'd0, 8'd30, 8'd65);

        if (fail == 0) $display("=== TAT CA TEST PASS ===");
        else           $display("=== CO %0d TEST FAIL ===", fail);
        $finish;
    end
endmodule
