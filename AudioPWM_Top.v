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
    input screenRefresh_i, bot_fire_i,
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

localparam BOT_FREQ_BITS   = 18;
// clocks
wire pwmClock_w, sampleClock_w;

// submodule outputs
wire [AUDIO_BITS-1:0] soundtrack_w, gunfire_w, jump_w, gf_w, j_w;   
wire gunfire_active_w, jump_active_w;

reg [AUDIO_BITS-1:0] pwmOn_r = 0;   // duty cycle register
wire[AUDIO_BITS:0] pwmOn_w;       // duty cycle wire
wire[AUDIO_BITS+1:0] pwmSum_w;

reg [AUDIO_BITS-1:0] pwmCount = 0;   // duty cycle register
reg audioPWM_r = 0;

// enables
reg soundtrackEnable_r = 1; 
// bot audio
reg[AUDIO_BITS-1:0] rand_audio_r = 1;
wire [AUDIO_BITS-1:0]rand_audio_w;
reg[5:0] rand_audio_frames = 0; 
reg bot_fire_r = 0, bot_fire_prev_r = 0, 
    bot_fire_latch_r = 0;
reg [BOT_FREQ_BITS : 1] bot_audio_timer_r = 1;   
wire bot_audio_feedback_w;
wire bot_fire_w;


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
        pwmOn_r     <= 0;     
    end
    else begin
        pwmOn_r     <= pwmOn_w[AUDIO_BITS-1:0];    
    end    
end

// generate pwm output    
always @(posedge pwmClock_w)
begin
    if (rst_i) begin
        pwmCount    <= 0;
        audioPWM_r  <= 0;

    end
    else begin
    // pwm output
        if (pwmCount < pwmOn_r) begin
            audioPWM_r <= 1;
        end
        else begin
            audioPWM_r <= 0;
        end    
    // pwm counter
        if (pwmCount == AUDIOBITMAX-1) begin
           pwmCount <= 0;
        end
        else begin
           pwmCount <= pwmCount + 1;
        end
     
    end    
end

always @(posedge clk100MHz_i) begin 
    if (rst_i) begin
        bot_fire_latch_r    <= 0;
        bot_fire_r          <= 0;
        bot_fire_prev_r     <= 0;  
        rand_audio_frames   <= 0;     
        rand_audio_r        <= 8'hFF;   
        bot_audio_timer_r   <= 1;
    end 
    else begin 
        bot_fire_r      <= bot_fire_i;
        bot_fire_prev_r <= bot_fire_r;
        bot_audio_timer_r<= {bot_audio_timer_r[BOT_FREQ_BITS-1:1], bot_audio_feedback_w};
        // latch 
        if (bot_fire_r & ~ bot_fire_prev_r) begin 
            bot_fire_latch_r <= 1;
        end 
        if (screenRefresh_i) begin           
            if (bot_fire_latch_r) begin          
                // audio duration timer, based on # frames
                if (&rand_audio_frames) begin 
                    rand_audio_frames <= 0;
                    bot_fire_latch_r  <= 0; // clear the latch
                end 
                else begin 
                    rand_audio_frames <= rand_audio_frames + 1;
                    bot_fire_latch_r  <= 1; // maintain the latch
                end 
            end 
        end 
        if(bot_fire_latch_r) begin 
        // generate audio
            if(bot_audio_timer_r == 0) 
                rand_audio_r<= {rand_audio_r[AUDIO_BITS-2:0], rand_audio_r[AUDIO_BITS-1] ^ rand_audio_r[3]};
            else 
                rand_audio_r <= rand_audio_r;  
        end
        else 
            rand_audio_r <= 8'hFF;
    end 
end 

assign bot_fire_w = bot_fire_r & ~ bot_fire_prev_r;

assign rand_audio_w = (bot_fire_latch_r) ? rand_audio_r : 0;
assign gf_w = gunfire_active_w ? gunfire_w : 0; 
assign j_w = jump_active_w ? jump_w : 0;
assign pwmSum_w = (soundtrack_w + gf_w + j_w + rand_audio_w)>>2;
assign pwmOn_w = pwmSum_w;//pwmSum_w[AUDIO_BITS:0];
                 //gunfire_active_w ? gunfire_w   + soundtrack_w>>1:
                 //jump_active_w    ? jump_w      + soundtrack_w>>1:
                 //bot_fire_latch_r ? rand_audio_r+ soundtrack_w>>1:
                 //                   soundtrack_w;
assign bot_audio_feedback_w = bot_audio_timer_r[BOT_FREQ_BITS] ~^ bot_audio_timer_r[11];

assign audioPWM_o   = audioPWM_r;   
assign audioPWM_n_o = ~audioPWM_o;

endmodule
