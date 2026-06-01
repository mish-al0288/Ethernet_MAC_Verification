`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 11.04.2026 15:43:43
// Design Name: 
// Module Name: ethernet_rx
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


module ethernet_rx (
    input  wire        rxd_clk,
    input  wire        rst_n,
    input  wire        rxd_dv,
    input  wire [3:0]  rxd,
    
    output reg         crc_error,
    output reg         crc_ok      
);

    parameter IDLE     = 2'b00;
    parameter HUNT_SFD = 2'b01;
    parameter PAYLOAD  = 2'b10;
    parameter CHECK    = 2'b11;

    reg [1:0]  state;
    reg [31:0] current_crc;
    reg [31:0] next_crc;
    integer    i;
    reg        feedback;

    // --- FSM ---
    always @(posedge rxd_clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= IDLE;
            current_crc <= 32'hFFFFFFFF;
            crc_error   <= 1'b0;
            crc_ok      <= 1'b0;
        end else begin
            case (state)

                IDLE: begin
                    current_crc <= 32'hFFFFFFFF;
                    
                    
                    if (rxd_dv == 1'b1) begin
                        crc_error <= 1'b0;
                        crc_ok    <= 1'b0;
                        state     <= HUNT_SFD;
                    end
                end

                HUNT_SFD: begin
                    if (rxd_dv == 1'b0) begin
                        state <= IDLE;
                    end else if (rxd == 4'hD) begin
                        state <= PAYLOAD;
                    end
                end

                PAYLOAD: begin
                    if (rxd_dv == 1'b1) begin
                        current_crc <= next_crc;  
                    end else begin
                        state <= CHECK;            
                    end
                end

                CHECK: begin
                    if (current_crc == 32'hDEBB20E3) begin
                        crc_ok    <= 1'b1;
                        crc_error <= 1'b0;
                    end else begin
                        crc_ok    <= 1'b0;
                        crc_error <= 1'b1;
                    end
                    state <= IDLE;
                end

            endcase
        end
    end

    // --- CRC math engine ---
    // State Guard, Only uses power during the PAYLOAD state.
    always @(*) begin
        next_crc = current_crc;
        if (state == PAYLOAD) begin
            for (i = 0; i < 4; i = i + 1) begin
                feedback = next_crc[0] ^ rxd[i];
                next_crc = next_crc >> 1;
                if (feedback)
                    next_crc = next_crc ^ 32'hEDB88320;
            end
        end
    end
    
    
    // synthesis translate_off
    // --- RX DEBUG TRACE LOGGER ---
    reg [3:0] stored_lower_nibble;
    reg is_upper_nibble;

    always @(posedge rxd_clk or negedge rst_n) begin
        if (!rst_n) begin
            is_upper_nibble <= 1'b0;
            stored_lower_nibble <= 4'h0;
        end else if (state == PAYLOAD) begin
            if (is_upper_nibble == 1'b0) begin
                // Cycle 1: Lower Nibble arrives. Memorize it!
                stored_lower_nibble <= rxd;
                is_upper_nibble <= 1'b1;
            end else begin
                // Cycle 2: Upper Nibble arrives. The Math is done for this byte!
                // Glue them together and print!
                $display("[RX LOG] Byte Received: %02h | 32-bit CRC so far: %08h", {rxd, stored_lower_nibble}, next_crc);
                is_upper_nibble <= 1'b0;
            end
        end else begin
            // Reset the tracker if we leave the PAYLOAD state
            is_upper_nibble <= 1'b0;
        end
    end
    // synthesis translate_on
    
    // --- INTEGRATED LOGIC ANALYZER (ILA) ---
    ila_0 rx_debug_camera (
        .clk    (rxd_clk),      // The camera needs to snap pictures at exactly 25 MHz
        .probe0 (rxd_dv),       // Width: 1
        .probe1 (rxd),          // Width: 4
        .probe2 (crc_ok),       // Width: 1
        .probe3 (crc_error),    // Width: 1
        .probe4 (current_crc),  // Width: 32
        .probe5 (state)         // Width: 2
    );

endmodule

