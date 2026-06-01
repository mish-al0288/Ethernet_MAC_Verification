`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11.04.2026 15:43:29
// Design Name: 
// Module Name: ethernet_tx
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




module ethernet_tx (
    input tx_clk,           
    input rst_n,            
    input tx_start,         
    input [7:0] data_in,    
    input tx_last_byte,     
    
    output reg tx_en,       
    output reg [3:0] txd,   
    output reg fifo_rd_en   
);

    parameter IDLE     = 2'b00;
    parameter PREAMBLE = 2'b01;
    parameter DATA     = 2'b10;
    parameter FCS      = 2'b11;

    reg [1:0] state;
    reg [7:0] byte_counter; 
    reg nibble_sel;         

    reg [31:0] current_crc;
    reg [31:0] final_crc;   
    reg [31:0] next_crc;    

    wire [31:0] magic_fcs;
    assign magic_fcs = ~final_crc; //  invert

    always @(posedge tx_clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            tx_en <= 1'b0;
            txd   <= 4'h0;
            fifo_rd_en <= 1'b0;
            byte_counter <= 8'd0;
            nibble_sel   <= 1'b0;
            current_crc  <= 32'hFFFFFFFF;
            final_crc    <= 32'hFFFFFFFF;
        end else begin
            case (state)
                IDLE: begin
                    tx_en <= 1'b0;
                    fifo_rd_en <= 1'b0;
                    current_crc <= 32'hFFFFFFFF; 
                    if (tx_start) begin
                        state <= PREAMBLE;
                        byte_counter <= 8'd0;
                        nibble_sel <= 1'b0;
                    end
                end
                
                PREAMBLE: begin
                    tx_en <= 1'b1;
                    if (nibble_sel == 1'b0) begin
                        txd <= 4'h5;          
                        nibble_sel <= 1'b1;
                    end else begin
                        if (byte_counter == 8'd7) begin // 8 bytes 
                            txd <= 4'hD;      
                            state <= DATA;    
                        end else begin
                            txd <= 4'h5;      
                        end
                        nibble_sel <= 1'b0;
                        byte_counter <= byte_counter + 1;
                    end
                end
                
                DATA: begin
                    tx_en <= 1'b1;

                    if (nibble_sel == 1'b0) begin
                        txd <= data_in[3:0]; 
                        current_crc <= next_crc;    
                        nibble_sel <= 1'b1;
                        fifo_rd_en <= 1'b0;  // Do not ask for data yet
                    end else begin
                        txd <= data_in[7:4];    
                        current_crc <= next_crc;    
                        nibble_sel <= 1'b0;
                        
                        if (tx_last_byte == 1'b1) begin 
                            state <= FCS;         
                            byte_counter <= 8'd0; 
                            fifo_rd_en <= 1'b0;
                            final_crc <= next_crc; // Latch safe CRC
                        end else begin
                            fifo_rd_en <= 1'b1; 
                        end
                    end
                end
                
                FCS: begin
                    tx_en <= 1'b1;
                    fifo_rd_en <= 1'b0;

                    case (byte_counter[2:0])
                        3'd0: txd <= magic_fcs[3:0];
                        3'd1: txd <= magic_fcs[7:4];
                        3'd2: txd <= magic_fcs[11:8];
                        3'd3: txd <= magic_fcs[15:12];
                        3'd4: txd <= magic_fcs[19:16];
                        3'd5: txd <= magic_fcs[23:20];
                        3'd6: txd <= magic_fcs[27:24];
                        3'd7: txd <= magic_fcs[31:28];
                    endcase

                    if (byte_counter == 8'd8) begin
                        state <= IDLE;         
                        tx_en <= 1'b0;
                        byte_counter <= 8'd0;
                        $display("Final crc redundant bit in inverted ,%08h ",magic_fcs);
                    end else begin
                        byte_counter <= byte_counter + 1;
                    end
                end
            endcase
        end
    end

    // Math Engine reads directly from the line
    reg [3:0] crc_data_in;
    always @(*) begin
        if (state == DATA) begin
            if (nibble_sel == 1'b0) crc_data_in = data_in[3:0];
            else crc_data_in = data_in[7:4];
        end else begin
            crc_data_in = 4'h0;
        end
    end

    integer i;
    reg feedback;
    reg [31:0] temp_crc;
    always @(*) begin
        temp_crc = current_crc;
        if (state == DATA) begin
            for (i = 0; i < 4; i = i + 1) begin
                feedback = temp_crc[0] ^ crc_data_in[i];
                temp_crc = temp_crc >> 1;
                if (feedback) begin
                    temp_crc = temp_crc ^ 32'hEDB88320; 
                end
            end
        end
        next_crc = temp_crc;
    end
    
    // --- TX DEBUG TRACE LOGGER ---
    // This block does not affect physical hardware. It only prints to the simulation console.
    always @(posedge tx_clk) begin
        // Only print during the DATA state, and only when the HIGH nibble (1'b1) finishes a full byte
        if (state == DATA && nibble_sel == 1'b1) begin
            $display("[TX LOG] Byte Sent: %02h | 32-bit CRC so far: %08h", data_in, next_crc);
        end
    end
    
endmodule


