`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/11/2025 11:52:36 AM
// Design Name: 
// Module Name: AudioClocks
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


module AudioClocks #(parameter SAMPLERATE = 20000, PWMCLKRATE = 5000000) 
    (
    input clk_i, rst_i,
    output reg pwmClock_o, sampleClock_o
    );
localparam SAMPLECLKCOUNT   = (100000000/SAMPLERATE/2) - 1;    
localparam PWMCLKCNT        = (100000000/PWMCLKRATE/2) - 1;

reg [11:0]pwmClockCount      = 0;
reg [15:0]sampleClockCount   = 0;

// PWM CLOCK
always @(posedge clk_i)
begin
    if(rst_i) begin
        pwmClockCount <= 0;
        pwmClock_o <= 1;
    end
    else begin
        if (pwmClockCount < PWMCLKCNT) begin
            pwmClockCount <= pwmClockCount + 1; 
        end
        else begin 
            pwmClock_o <= ~pwmClock_o;
            pwmClockCount <= 0;    
        end
    end    
end 

// SAMPLE CLOCK
always @(posedge clk_i)
begin
    if(rst_i) begin
        sampleClockCount <= 0;
        sampleClock_o <= 1;
    end
    else begin
        if (sampleClockCount < SAMPLECLKCOUNT) begin
            sampleClockCount <= sampleClockCount + 1;         
        end
        else begin
            sampleClock_o <= ~sampleClock_o;
            sampleClockCount <= 0; 
        end      
    end    
end 

    
endmodule
