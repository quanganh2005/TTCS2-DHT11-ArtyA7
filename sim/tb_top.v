`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11/21/2026 03:13:29 PM
// Design Name: 
// Module Name: tb_top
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


module tb_top;
    reg clk = 0, rst = 1;
    reg rx_pin = 1;
    wire tx_pin;
    wire [3:0] led;
    wire dht_data;
    pullup(dht_data);

    top #(.SEC_CLKS(500_000), .T_START(200)) dut (
        .clk(clk), .btn0(rst), .sw(4'd0),
        .uart_rx_pin(rx_pin), .uart_tx_pin(tx_pin),
        .dht_data(dht_data), .led(led)
    );

    always #5 clk = ~clk;

    localparam BIT = 8680;

    reg model_oe = 0;
    assign dht_data = model_oe ? 1'b0 : 1'bz;

    task send_bit(input b);
        begin
            model_oe = 1; #50_000;
            model_oe = 0; #(b ? 70_000 : 26_000);
        end
    endtask

    task send_frame(input [39:0] frame);
        integer i;
        begin
            #30_000;
            model_oe = 1; #80_000;
            model_oe = 0; #80_000;
            for (i = 39; i >= 0; i = i - 1) send_bit(frame[i]);
            model_oe = 1; #50_000;
            model_oe = 0;
        end
    endtask

    integer n = 0;
    always begin
        @(negedge dht_data);
        @(posedge dht_data);
        case (n)
            1: ;
            2: send_frame({8'd60, 8'd0, 8'd28, 8'd0, 8'h00});
            3: send_frame({8'd65, 8'd0, 8'd30, 8'd0, 8'h5F});
            default: send_frame({8'd60, 8'd0, 8'd28, 8'd0, 8'h58});
        endcase
        n = n + 1;
    end

    reg [7:0] rxb;
    integer k;
    always @(negedge tx_pin) begin
        #(BIT + BIT/2);
        for (k = 0; k < 8; k = k + 1) begin
            rxb[k] = tx_pin;
            if (k < 7) #(BIT);
        end
        $write("%c", rxb);
    end

    task send_cmd(input [7:0] b);
        integer j;
        begin
            rx_pin = 0; #(BIT);
            for (j = 0; j < 8; j = j + 1) begin rx_pin = b[j]; #(BIT); end
            rx_pin = 1; #(BIT);
        end
    endtask

    initial begin
        #100 rst = 0;
        $display("=== chay mac dinh, chu ky 2 giay (mo phong: 10 ms/lan) ===");
        #62_000_000;
        $display("=== gui S: tam dung ===");
        send_cmd("S");
        #40_000_000;
        $display("=== gui S: chay lai ===");
        send_cmd("S");
        #30_000_000;
        $display("=== gui R: dat lai seq ===");
        send_cmd("R");
        #30_000_000;
        $display("=== gui 3: chu ky 10 giay ===");
        send_cmd("3");
        #60_000_000;
        $display("=== xong ===");
        $finish;
    end
endmodule
