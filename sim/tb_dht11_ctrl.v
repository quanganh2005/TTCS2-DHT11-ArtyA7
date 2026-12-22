`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/20/2026 04:33:20 PM
// Design Name: 
// Module Name: tb_dht11_ctrl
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


module tb_dht11_ctrl;
    reg clk = 0, rst = 1;
    wire dht_data;
    wire [7:0] temp, humi;
    wire valid, err;

    // ?i?n tr? kéo lên (DATA ? m?c 1 khi không ai kéo xu?ng)
    pullup(dht_data);

    // Rút ng?n th?i gian ch? ?? mô ph?ng nhanh (chip th?t: 2 s và 20 ms)
    dht11_ctrl #(.T_WAIT(3000), .T_START(200)) dut (
        .clk(clk), .rst(rst), .dht_data(dht_data),
        .temp(temp), .humi(humi), .valid(valid), .err(err)
    );

    always #5 clk = ~clk;   // 100 MHz

    // ---------- Model DHT11 gi? ----------
    reg model_oe = 0;
    assign dht_data = model_oe ? 1'b0 : 1'bz;

    task send_bit(input b);
        begin
            model_oe = 1; #50_000;               // 50 us th?p
            model_oe = 0; #(b ? 70_000 : 26_000); // cao: 70 us = bit 1, 26 us = bit 0
        end
    endtask

    task send_frame(input [39:0] frame);
        integer i;
        begin
            @(negedge dht_data);                 // FPGA kéo xu?ng (start)
            @(posedge dht_data);                 // FPGA th? ra
            #30_000;                             // DHT11 ch? 30 us
            model_oe = 1; #80_000;               // ph?n h?i: 80 us th?p
            model_oe = 0; #80_000;               // 80 us cao
            for (i = 39; i >= 0; i = i - 1)
                send_bit(frame[i]);
            model_oe = 1; #50_000;               // 50 us th?p k?t thúc
            model_oe = 0;
        end
    endtask

    initial begin
        #100 rst = 0;
        // Frame 1: ?? ?m 60%, nhi?t ?? 28°C, checksum = 0x3C + 0x1C = 0x58
        send_frame({8'd60, 8'd0, 8'd28, 8'd0, 8'h58});
        // Frame 2: ?? ?m 65%, nhi?t ?? 30°C, checksum = 0x41 + 0x1E = 0x5F
        send_frame({8'd65, 8'd0, 8'd30, 8'd0, 8'h5F});
        #200_000;
        $finish;
    end
endmodule
