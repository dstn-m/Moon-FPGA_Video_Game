`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/11/2023 07:47:52 PM
// Design Name: 
// Module Name: scroll_clk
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


module MoonGameClocks(
    input clk_i, rst_i,
    output clk_1k_o
    );
    
localparam CNT1KHZ      = 25000000 / 1000 / 2;

reg clk_1kHz_r = 0;
reg[15:0] cnt_1kHz_r = 0;

    
always @(posedge clk_i)
begin
    if(rst_i) begin
        clk_1kHz_r <= 0; 
        cnt_1kHz_r <= 0;
    end
    else begin
        if (cnt_1kHz_r == CNT1KHZ) begin
            clk_1kHz_r <= 1;//~clk_1kHz_r; 
            cnt_1kHz_r = 0;
        end
        else begin
            clk_1kHz_r <= 0;
            cnt_1kHz_r <= cnt_1kHz_r + 1;
        end    
    end    
end                   
    
assign clk_1k_o = clk_1kHz_r; 

endmodule
