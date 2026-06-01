`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11.04.2026 15:47:22
// Design Name: 
// Module Name: tb_ethernet_tx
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


module tb_ethernet_tx;

    parameter PAYLOAD_SIZE = 200; 

    reg tx_clk;
    reg rst_n;
    reg tx_start;
    reg [7:0] data_in;  
    reg tx_last_byte; 
    
    wire tx_en;
    wire [3:0] txd;
    wire fifo_rd_en;    

    ethernet_tx uut (
        .tx_clk(tx_clk),
        .rst_n(rst_n),
        .tx_start(tx_start),
        .data_in(data_in),
        .tx_last_byte(tx_last_byte),
        .tx_en(tx_en),
        .txd(txd),
        .fifo_rd_en(fifo_rd_en)
    );

    always #20 tx_clk = ~tx_clk; 

    // POSITIVE EDGE FAKE FIFO 
    reg [7:0] fake_fifo [0:1999];  
    integer read_ptr;
  	integer j;
    integer actual_tx_size;
    
    initial begin


	for (j = 0; j < 2000; j = j + 1) begin
            fake_fifo[j] = 8'h00; 
        end

        $readmemh("golden_packet200.txt", fake_fifo);
      
      	// --- PADDING LOGIC ---
      
      	if (PAYLOAD_SIZE < 60) begin
            // Fill the rest of the array with zeros until we hit 60
            for (j = PAYLOAD_SIZE; j < 60; j = j + 1) begin
                fake_fifo[j] = 8'h00; 
            end
            actual_tx_size = 60; 
        end else begin
            actual_tx_size = PAYLOAD_SIZE;
        end
      
      
        read_ptr = 0;
        data_in = fake_fifo[0]; 
        tx_last_byte = 1'b0;
    end
    
    always @(negedge tx_clk) begin
        if (fifo_rd_en == 1'b1) begin
            read_ptr <= read_ptr + 1;       
            data_in <= fake_fifo[read_ptr + 1]; 
        end
        
      
      	// Use the new actual_tx_size to trigger the finish line!
        if (read_ptr == (actual_tx_size - 1)) begin
            tx_last_byte <= 1'b1; 
        end else begin
            tx_last_byte <= 1'b0;
        end
    end

    // FILE 
    integer file_out;
    reg [3:0] stored_lower_nibble;
    reg is_upper_nibble;

    initial begin
        file_out = $fopen("transmitted_packet.txt", "w");
        is_upper_nibble = 1'b0;
    end

    always @(negedge tx_clk) begin
        if (tx_en == 1'b1) begin
            if (is_upper_nibble == 1'b0) begin
                stored_lower_nibble = txd; 
                is_upper_nibble = 1'b1;    
            end else begin
                $fdisplay(file_out, "%02h", {txd, stored_lower_nibble});
                is_upper_nibble = 1'b0;    
            end
        end
    end

    // MAIN SEQUENCE
    initial begin
        tx_clk = 1'b0;
        rst_n = 1'b0;
        tx_start = 1'b0;
        
        #100; rst_n = 1'b1;
        #100;
        
        @(negedge tx_clk); tx_start = 1'b1;
        @(negedge tx_clk); tx_start = 1'b0; 
        
        #50000;
        $fclose(file_out);
        $stop; 
    end

endmodule
