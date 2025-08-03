`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/11/2025 11:51:15 AM
// Design Name: 
// Module Name: AudioPWM_Top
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


module AudioPWM_Top(
    input clk100MHz_i, rst_i, trigger_i, jump_i,
    output audioPWM_o, audioPWM_n_o
    );

// local parameters 
localparam SAMPLERATE       = 20000;
localparam SAMPLEBITS       = 14;
localparam AUDIOBITMAX      = 250;
localparam PWMCLKRATE       = SAMPLERATE*AUDIOBITMAX; 
localparam AUDIO_BITS       = 8;
localparam ST_ADDR_BITS     = 16;
localparam MAX_ST_ADDR      = 40169;

localparam GUN_ADDR_BITS    = 13;
localparam GUN_MAX_ADDR     = 4179;

localparam JUMP_ADDR_BITS    = 13;
localparam JUMP_MAX_ADDR     = 4179;

localparam VPWR_PWM_F       = 500;
localparam VPWR_COUNTMAX    = 100000000/VPWR_PWM_F/2;

// clocks
wire pwmClock_w, sampleClock_w;

// submodule outputs
wire [AUDIO_BITS-1:0] soundtrack_w, gunfire_w, jump_w;   
wire gunfire_active_w, jump_active_w;

reg [AUDIO_BITS-1:0] pwmOn_r = 0;   // duty cycle register
wire[AUDIO_BITS:0] pwmOn_w;       // duty cycle wire

reg [AUDIO_BITS-1:0] pwmCount = 0;   // duty cycle register
reg audioPWM_r = 0;

// enables
reg soundtrackEnable_r = 1; 


//- Audio Clocks -//
// input :  100MHz clock, rst
// outputs: 4kHz sample clock, 
AudioClocks #(.SAMPLERATE(SAMPLERATE), .PWMCLKRATE(PWMCLKRATE)) AC1
             (.clk_i(clk100MHz_i), .rst_i(rst_i), .pwmClock_o(pwmClock_w), .sampleClock_o(sampleClock_w)); 

//- Soundtrack Audio -//
// input :  pwm clock, sample clock, rst
// outputs: pwm cycles
SoundtrackAudioGenerator #(.AUDIO_BITS(AUDIO_BITS), .ADDR_BITS(ST_ADDR_BITS), .MAX_ADDR(MAX_ST_ADDR)) SAG
                          (.sampleClock_i(sampleClock_w), .rst_i(rst_i), .pwmVal_o(soundtrack_w));      

triggeredAudioGenerator #(.AUDIO_BITS(AUDIO_BITS), .ADDR_BITS(GUN_ADDR_BITS), .MAX_ADDR(GUN_MAX_ADDR)) GUNFIRE
                          (.sampleClock_i(sampleClock_w), .rst_i(rst_i), .trigger_i(trigger_i), .pwmVal_o(gunfire_w), .active_o(gunfire_active_w)); 
                          
triggeredAudioGenerator2 #(.AUDIO_BITS(AUDIO_BITS), .ADDR_BITS(JUMP_ADDR_BITS), .MAX_ADDR(JUMP_MAX_ADDR)) JUMP
                          (.sampleClock_i(sampleClock_w), .rst_i(rst_i), .trigger_i(jump_i), .pwmVal_o(jump_w), .active_o(jump_active_w));                                 

// load pwm duty cycle register     
always @(posedge sampleClock_w)
begin
    if (rst_i) begin
        pwmOn_r = 0;
    end
    else begin
        pwmOn_r = pwmOn_w[AUDIO_BITS-1:0];    
    end    
end

// generate pwm output    
always @(posedge pwmClock_w)
begin
    if (rst_i) begin
        pwmCount = 0;
        audioPWM_r = 0;
    end
    else begin
    // pwm output
        if (pwmCount < pwmOn_r) begin
            audioPWM_r = 1;
        end
        else begin
            audioPWM_r = 0;
        end    
    // pwm counter
        if (pwmCount == AUDIOBITMAX-1) begin
           pwmCount = 0;
        end
        else begin
           pwmCount = pwmCount + 1;
        end
    end    
end



assign pwmOn_w = gunfire_active_w ? gunfire_w + soundtrack_w>>1:
                 jump_active_w    ? jump_w + soundtrack_w>>1:
                                    soundtrack_w;
assign audioPWM_o = audioPWM_r;   
assign audioPWM_n_o = ~audioPWM_o;

endmodule
