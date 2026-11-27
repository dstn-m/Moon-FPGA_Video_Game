`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/26/2025 
// Design Name: 
// Module Name: GunfireSoundGenerator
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


module triggeredAudioGenerator2 #(parameter AUDIO_BITS = 8, ADDR_BITS = 13, MAX_ADDR = 8033) 
    (
    input clk_i, sampleClock_i, rst_i, trigger_i,
    output active_o,
    output [AUDIO_BITS-1:0] pwmVal_o
    );

reg [ADDR_BITS-1:0] rom_addr_r = MAX_ADDR;
wire [ADDR_BITS-1:0] rom_addr_w;
  
//- Soundtrack ROM -//
// input :  clock, address
// outputs: pwm value 
JumpAudio_rom #(.AUDIO_BITS(AUDIO_BITS), .ADDR_BITS(ADDR_BITS)) GFAR
             (.clk_i(clk_i), .rom_addr_i(rom_addr_w), .audioByte_o(pwmVal_o));     
    
always @(posedge clk_i)
begin
    if(rst_i) begin
        rom_addr_r <= 0;
    end
    else begin  
        if(sampleClock_i) begin 
            if (trigger_i) begin
                rom_addr_r <= 0;
            end
            else begin
                if (rom_addr_r < MAX_ADDR) begin
                    rom_addr_r <= rom_addr_r + 1;
                end   
            end         
        end     
    end 
end
       
assign rom_addr_w = rom_addr_r;

assign active_o = (rom_addr_r == MAX_ADDR) ? 0 : 1;
     
endmodule
