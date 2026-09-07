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
wire[AUDIO_BITS:0]   pwmOn_w;       // duty cycle wire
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

//- Audio Clocks -//
// input :  100MHz clock, rst
// outputs: 4kHz sample clock, pwm clock 
AudioClocks #(.SAMPLERATE(SAMPLERATE), .PWMCLKRATE(PWMCLKRATE)) AC1
             (.clk_i(clk100MHz_i), .rst_i(rst_i), .pwmClock_o(pwmClock_w), .sampleClock_o(sampleClock_w)); 

//- Soundtrack Audio -//
// input :  pwm clock, sample clock, rst
// outputs: pwm cycles
SoundtrackAudioGenerator #(.AUDIO_BITS(AUDIO_BITS), .ADDR_BITS(ST_ADDR_BITS), .MAX_ADDR(MAX_ST_ADDR)) SAG
                          (.clk_i(clk100MHz_i), .sampleClock_i(sampleClock_w), .rst_i(rst_i), .pwmVal_o(soundtrack_w));      

triggeredAudioGenerator #(.AUDIO_BITS(AUDIO_BITS), .ADDR_BITS(GUN_ADDR_BITS), .MAX_ADDR(GUN_MAX_ADDR)) GUNFIRE
                          (.clk_i(clk100MHz_i), .sampleClock_i(sampleClock_w), .rst_i(rst_i), .trigger_i(trigger_i), .pwmVal_o(gunfire_w), .active_o(gunfire_active_w)); 
                          
triggeredAudioGenerator2 #(.AUDIO_BITS(AUDIO_BITS), .ADDR_BITS(JUMP_ADDR_BITS), .MAX_ADDR(JUMP_MAX_ADDR)) JUMP
                          (.clk_i(clk100MHz_i), .sampleClock_i(sampleClock_w), .rst_i(rst_i), .trigger_i(jump_i), .pwmVal_o(jump_w), .active_o(jump_active_w));                                 

// load pwm duty cycle register   
reg smp_clk_r, smp_clk_p_r, pwm_clk_r, pwm_clk_p_r;
wire smp_en_w;
  
always @(posedge clk100MHz_i)
begin
    if (rst_i) begin
        pwmOn_r     <= 0;   
        smp_clk_r   <= 0;
        smp_clk_p_r <= 0;        
    end
    else begin
        smp_clk_r   <= sampleClock_w;
        smp_clk_p_r <= smp_clk_r;
        // change output on rising edge of sample clock
        pwmOn_r     <= (smp_en_w) ? pwmOn_w[AUDIO_BITS-1:0] : pwmOn_r;    
    end    
end

// generate pwm output    
always @(posedge clk100MHz_i)
begin
    if (rst_i) begin
        pwmCount    <= 0;
        audioPWM_r  <= 0;
        pwm_clk_r   <= 0;
        pwm_clk_p_r <= 0;                   
    end
    else begin
        pwm_clk_r   <= pwmClock_w;
        pwm_clk_p_r <= pwm_clk_r;    
        // rising edge of pwm_clk
        if(pwm_clk_r && ~pwm_clk_p_r) begin  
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
end

// create pseudo-random audio when bots fire their weapons 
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
        // xnor lfsr implemented using nandland as a reference, use as 18bit clock divider (100MHz / (2^18-1)) ~ 381 Hz base frequency
        bot_audio_timer_r<= {bot_audio_timer_r[BOT_FREQ_BITS-1:1], bot_audio_feedback_w};  
        // double register the input signal for edge detection
        bot_fire_r      <= bot_fire_i;  
        bot_fire_prev_r <= bot_fire_r;
        
        // latch flag true when edge detected
        // will stay true until audio generation is complete
        if (bot_fire_r & ~ bot_fire_prev_r) begin 
            bot_fire_latch_r <= 1;                 
        end
        // audio duration timer, based on # frames        
        if (screenRefresh_i) begin           
            if (bot_fire_latch_r) begin                        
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
        // generate audio while the latch is true     
        if(bot_fire_latch_r) begin 
            if(bot_audio_timer_r == 0) 
                rand_audio_r<= {rand_audio_r[AUDIO_BITS-2:0], rand_audio_r[AUDIO_BITS-1] ^ rand_audio_r[3]};    // xor lfsr for random audio signal
            else 
                rand_audio_r <= rand_audio_r;  
        end
        else 
            rand_audio_r <= 8'hFF;  // seed the lfsr
    end 
end 

assign smp_en_w = smp_clk_r && ~smp_clk_p_r;

assign rand_audio_w = (bot_fire_latch_r) ? rand_audio_r : 0;        // feed output to rand_audio_w when active
assign gf_w = gunfire_active_w ? gunfire_w : 0;                     // feed output to gf_w when active
assign j_w = jump_active_w ? jump_w : 0;                            // feed output to j_w when active
assign pwmSum_w = (soundtrack_w + gf_w + j_w + rand_audio_w)>>1; // 2 ? right shift sum to avoid clipping audio
assign pwmOn_w = pwmSum_w;  
assign bot_audio_feedback_w = bot_audio_timer_r[BOT_FREQ_BITS] ~^ bot_audio_timer_r[11];    // bot audio feedback bit

assign audioPWM_o   = audioPWM_r;   
assign audioPWM_n_o = ~audioPWM_o;

endmodule
