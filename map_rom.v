`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/11/2023 07:41:39 PM
// Design Name: 
// Module Name: map_rom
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


module map_rom #(parameter ADDR_SIZE = 8, MEM_SIZE = 32)
    (
    input clk_i,
    input [ADDR_SIZE-1:0] mem_addr_i,
    output reg [MEM_SIZE-1:0] map_mem_data_o
    );
    
//reg[ADDR_SIZE-1:0] mem_addr;

//always @ (posedge clk_i) begin
//    mem_addr <= mem_addr_i;            // latch in current address
//end    
    
always @*
    case(mem_addr_i) 
		5'd0: map_mem_data_o 		= 32'b10000000_11111100_11111100_11111100;
		5'd1: map_mem_data_o 		= 32'b00100000_00001000_00001000_11111100;
		5'd2: map_mem_data_o 		= 32'b00000000_00000000_00000000_10000000;
		5'd3: map_mem_data_o 		= 32'b00000000_00000000_00000000_10000000;
		5'd4: map_mem_data_o 		= 32'b00000000_00000000_01000000_11111100;
		5'd5: map_mem_data_o 		= 32'b00000000_01000000_11111100_11111100;
		5'd6: map_mem_data_o 		= 32'b00000000_10000000_11111100_11111100;
		5'd7: map_mem_data_o 		= 32'b00000000_00100000_00001000_00001000;
		5'd8: map_mem_data_o 		= 32'b00000000_00000000_00000000_00000000;
		5'd9: map_mem_data_o 		= 32'b00000000_00000100_00000010_00000000;
		5'd10: map_mem_data_o 		= 32'b00000000_00000000_00000000_00000000;
		5'd11: map_mem_data_o 		= 32'b00000000_00000000_00000000_01000000;
		5'd12: map_mem_data_o 		= 32'b00000000_00000000_01000000_11111100;
		5'd13: map_mem_data_o 		= 32'b00000000_00000000_10000000_11111100;
		5'd14: map_mem_data_o 		= 32'b00000000_00000100_11111100_11111100;
		5'd15: map_mem_data_o 		= 32'b00000000_00000000_10000000_11111100;
		5'd16: map_mem_data_o 		= 32'b00000000_00000000_00100000_00001000;
		5'd17: map_mem_data_o 		= 32'b00000000_00000000_00000000_00000010;
		5'd18: map_mem_data_o 		= 32'b00000000_00000000_00000000_00000010;
		5'd19: map_mem_data_o 		= 32'b00000000_00000000_00000000_01000000;
		5'd20: map_mem_data_o 		= 32'b00000000_00000000_01000000_10000000;
		5'd21: map_mem_data_o 		= 32'b00000000_01000000_11111100_10000000;
		5'd22: map_mem_data_o 		= 32'b00000100_11111100_11111100_10000000;
		5'd23: map_mem_data_o 		= 32'b00000000_00100000_11111100_10000000;
		5'd24: map_mem_data_o 		= 32'b00000000_00000000_00100000_10000000;
		5'd25: map_mem_data_o 		= 32'b00000000_00000000_00000000_00100000;
		5'd26: map_mem_data_o 		= 32'b00000000_00000000_00000000_00000000;
		5'd27: map_mem_data_o 		= 32'b00000000_00000000_00000000_01000000;
		5'd28: map_mem_data_o 		= 32'b00000000_00000000_00000000_10000000;
		5'd29: map_mem_data_o 		= 32'b01000000_00010000_00010000_11111100;
		5'd30: map_mem_data_o 		= 32'b00000010_00000010_00000010_00000010;
        default: map_mem_data_o = 8'b00000000;     
    endcase      
endmodule
