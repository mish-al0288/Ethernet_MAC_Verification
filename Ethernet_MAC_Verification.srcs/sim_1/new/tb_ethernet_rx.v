`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11.04.2026 15:46:34
// Design Name: 
// Module Name: tb_ethernet_rx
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



module tb_ethernet_rx;

    reg rxd_clk;
    reg rst_n;
    reg rxd_dv;
    reg [3:0] rxd;
    
    wire crc_error;
    wire crc_ok;
    
    reg [7:0] incoming_packet [0:1999]; 
    integer i, j;
    
    ethernet_rx uut (
        .rxd_clk(rxd_clk),
        .rst_n(rst_n),
        .rxd_dv(rxd_dv),
        .rxd(rxd),
        .crc_error(crc_error),
        .crc_ok(crc_ok)
    );
    
    always #20 rxd_clk = ~rxd_clk;
    
    initial begin 
        rxd_clk = 1'b0;
        rst_n   = 1'b0;
        rxd_dv  = 1'b0;
        rxd     = 4'h0;
        
        // 1. THE FIX: Wipe all 2000 slots with zeros so we never hit an 'X' again!
        for(j = 0; j < 2000; j = j + 1) begin
            incoming_packet[j] = 8'h00;
        end
        
        // 2. Load the perfectly generated packet
        $readmemh("transmitted_packet.txt", incoming_packet);
        
        #100; rst_n = 1'b1; #100;
        
        // Wake up the Rx Module
        @(negedge rxd_clk);
        rxd_dv = 1'b1;
        
        // Exactly 72 loops
        for(i = 0; i < 212; i = i + 1) begin 
            @(negedge rxd_clk);
            rxd = incoming_packet[i][3:0]; 
            
            @(negedge rxd_clk);
            rxd = incoming_packet[i][7:4]; 
        end
        
        // 3. packet is over. Wait exactly ONE negedge to let the 
        // Rx module read the final nibble, then kill the line instantly.
        @(negedge rxd_clk);
        rxd_dv = 1'b0; 
        rxd    = 4'h0; // Force the wire to 0 so it doesn't float
        
        #200; 
        $stop; 
    end
 
endmodule