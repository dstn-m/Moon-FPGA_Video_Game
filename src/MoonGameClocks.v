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
    output en_1kHz_o
    );
    
localparam CNT1KHZ      = 100000000 / 1000 / 2;

reg pulse_1kHz_r = 0;
reg[15:0] cnt_1kHz_r = 0;

    
always @(posedge clk_i)
begin
    if(rst_i) begin
        pulse_1kHz_r <= 0; 
        cnt_1kHz_r <= 0;
    end
    else begin
        if (cnt_1kHz_r == CNT1KHZ) begin
            pulse_1kHz_r <= 1;//~pulse_1kHz_r; 
            cnt_1kHz_r = 0;
        end
        else begin
            pulse_1kHz_r <= 0;
            cnt_1kHz_r <= cnt_1kHz_r + 1;
        end    
    end    
end                   
    
assign en_1kHz_o = pulse_1kHz_r; 

endmodule
