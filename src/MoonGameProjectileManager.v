`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 09/10/2025 
// Design Name: 
// Module Name: MoonGameProjectileManager
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description:
//  I will note up front that this was probably not an efficient way to implement
//  the game projectiles, but it was a good opportunity to get some experience with 
//  using the 'generate' feature of Verilog. 
//  
//  This module handles the animation for both the bot and player lasers. Essentially, 
//  one state machine was written for each and the 'generate' feature was used to duplicate
//  the logic. Each generated process has an 'active' bit that is used somewhat as a select 
//  signal in a multiplexer. When the 'fire' signal is received, the process muxes down to the 
//  first inactive laser and activates it.   
//
//  The player lasers travel in a straight horizontal line, while the bot lasers utilize an  
//  imperfect implementation of the Bresenham algorithm adaptation found here:
//  https://projectf.io/posts/lines-and-triangles/ 
//  to fire the lasers towards the player at whatever y-coordinate they happen to be. 
//  There is some wobble, which may be expected, but the implementation here also resulted in lasers 
//  sometimes getting into an unknown state where they would be fixed in place. 
//  I believe it was to do with these calculations here both being false at the same time: 
//
//    bot_laser_movx_r[gii] = (2*bot_laser_err_r[gii] >=  bot_laser_dy_r[gii]);
//    bot_laser_movy_r[gii] = (2*bot_laser_err_r[gii] <=  bot_laser_dx_r[gii]);
//
//  I got around this flaw by simply having the laser enter the 'done' state whenever this occured, or
//  if the laser reached its target x-coordinate, whichever happens first. This has worked out quite 
//  well during gameplay. The other limitation of the algorithm is that the bots cannot shoot straight up 
//  or down, but this actually is a nice feature during gameplay. 
//
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module MoonGameProjectileManager #(
                              `include "MoonGameParams.v"
                              ,
                              `include "MoonGameMapParams.v"
                              )
    (
    input clk_i, rst_i, fwd_i, rvs_i,
    input frameRefresh_i, player_dir_i, fire_i, laserImpact_i, bot_fire_i,
    input [10:0] pix_x, pix_y, bot_x_i, bot_y_i,
    input [9:0]player_x_i, player_y_i,
	output playerLaser_active_o, botLaser_active_o, 
    output [11:0] color_o	
    //output [7:0] test_o,  // debug 
    );

localparam LASER_XY 	= 16;
localparam LASER_X_INCR = 4;
localparam BOT_LASER_INC= 4;
localparam LASER_IDLE   = 3'b000,
           LASER_ACTIVE = 3'b001,
           LASER_DONE   = 3'b010,
           LASER_SETUP_0= 3'b011,
           LASER_SETUP_1= 3'b100;

//////////////////////////////////////////////////////////////////////////////////
localparam  LASER_X_F_OFFSET= 54,
            LASER_X_R_OFFSET= 7,
            LASER_Y_OFFSET  = 17;
           
reg [2:0] laser_st_r        [MAX_PLAYER_LASERS-1:0];//         
reg [1:0] laser_seq_timer_r [MAX_PLAYER_LASERS-1:0];//   
reg       laser_dir_r       [MAX_PLAYER_LASERS-1:0];//          
reg[9:0]  laser_x_r         [MAX_PLAYER_LASERS-1:0],//      
          laser_y_r         [MAX_PLAYER_LASERS-1:0];//      
               
wire[3:0] laser_col_w       [MAX_PLAYER_LASERS-1:0];
wire[4:0] laser_row_w       [MAX_PLAYER_LASERS-1:0], 
          laser_offset_w    [MAX_PLAYER_LASERS-1:0];
reg [MAX_PLAYER_LASERS-1:0] active_lasers_r = 0,                            
                            laser_en_r = 0;          
reg [MAX_PLAYER_LASERS-1:0]playerLaser_impact_r = 0;
wire [MAX_PLAYER_LASERS-1:0]playerLaser_active_w;           
reg[8:0] playerLaser_addr_r;

wire[11:0] playerLaser_color;   
//////////////////////////////////////////////////////////////////////////////////
localparam MAX_BOT_LASERS = 32;
reg[10:0] bot_latch_x_r, bot_latch_y_r;
reg [10:0] bot_laser_x0_r     [MAX_BOT_LASERS-1:0];
reg [10:0] bot_laser_y0_r     [MAX_BOT_LASERS-1:0];
reg [10:0] bot_laser_x1_r     [MAX_BOT_LASERS-1:0];
reg [10:0] bot_laser_y1_r     [MAX_BOT_LASERS-1:0];

reg [10:0] bot_laser_x_curr_r [MAX_BOT_LASERS-1:0];
reg [10:0] bot_laser_y_curr_r [MAX_BOT_LASERS-1:0];

reg signed [11:0] bot_laser_dx_r     [MAX_BOT_LASERS-1:0];
reg signed [11:0] bot_laser_dy_r     [MAX_BOT_LASERS-1:0];
reg signed [11:0] bot_laser_err_r    [MAX_BOT_LASERS-1:0];
reg bot_laser_movx_r    [MAX_BOT_LASERS-1:0];
reg bot_laser_movy_r    [MAX_BOT_LASERS-1:0];


reg [MAX_BOT_LASERS-1:0]botLaserStart;
reg [MAX_BOT_LASERS-1:0] bot_laser_index_active_r = 0;
reg [MAX_BOT_LASERS-1:0] bot_laser_en_r;

reg [2:0] bot_laser_st_r        [MAX_BOT_LASERS-1:0];//         = LASER_IDLE;
reg [4:0] bot_laser_seq_timer_r [MAX_BOT_LASERS-1:0];//   = 0;
reg [4:0] bot_laser_moves_r [MAX_BOT_LASERS-1:0];//   = 0;
reg [4:0] bot_laser_move_lim_r [MAX_BOT_LASERS-1:0];

reg [MAX_BOT_LASERS-1:0]bot_laser_dir_r;
reg bot_fire_i_prev_r;
wire bot_fire_w;

reg[7:0] botLaser_addr_r;

wire[2:0] bot_laser_col_w       [MAX_BOT_LASERS-1:0];
wire[3:0] bot_laser_row_w       [MAX_BOT_LASERS-1:0], 
          bot_laser_offset_w    [MAX_BOT_LASERS-1:0];
reg  [MAX_BOT_LASERS-1:0]bot_active_lasers_r;
wire [MAX_BOT_LASERS-1:0]botLaser_active_w;

wire[11:0] botLaser_color;
///////////////////////////////////
// ROMS 
///////////////////////////////////
playerLaser_rom P_LASER_ROM (.clk_i(clk_i), .addr(playerLaser_addr_r), .color_o(playerLaser_color));

botLaser_rom    B_LASER_ROM (.clk_i(clk_i), .addr(botLaser_addr_r), .color_o(botLaser_color));
//////////////////////////////////////////////////////////////////////
integer init;
initial begin 
    for (init = 0; init < MAX_PLAYER_LASERS; init = init + 1) begin
        laser_st_r[init]        <= LASER_IDLE;
        laser_dir_r[init]       <= DIR_FWD;
        laser_x_r[init]         <= 0;
        laser_y_r[init]         <= 0;
        laser_seq_timer_r[init] <= 0;
    end 
end 

//////////////////////////////////////////////////////////////////////
// GENERATE LASER CONTROL BLOCKS
///////////////////////////////////
generate 
genvar gi;
for (gi=0; gi<=(MAX_PLAYER_LASERS-1); gi=gi+1) begin : GEN_LASER

                    
always @ (posedge clk_i) begin : LASER_FSM_
    if(rst_i) begin 
        laser_st_r[gi]              <= LASER_IDLE;
        laser_dir_r[gi]             <= DIR_FWD;
        laser_x_r[gi]               <= player_x_i + LASER_X_F_OFFSET;
        laser_y_r[gi]               <= player_y_i + LASER_Y_OFFSET;
        laser_seq_timer_r[gi]       <= 0;
        active_lasers_r[gi]         <= 0;
        playerLaser_impact_r[gi]    <= FALSE;
    end 
    else begin 
        playerLaser_impact_r[gi] <= (laserImpact_i && playerLaser_active_w[gi]) ? TRUE : FALSE; // laser and bot overlap during display
        case(laser_st_r[gi])
            LASER_IDLE : begin
                laser_seq_timer_r[gi] <= 0;
                 
                if (laser_en_r[gi]) begin 
                    laser_st_r[gi]          <= LASER_ACTIVE;
                    laser_dir_r[gi]         <= player_dir_i;
                    laser_seq_timer_r[gi]   <= 0;       
                    laser_y_r[gi]           <= player_y_i + LASER_Y_OFFSET;         
                    laser_x_r[gi]           <= (player_dir_i == DIR_FWD) ? player_x_i + LASER_X_F_OFFSET : player_x_i - LASER_X_R_OFFSET;
                    // SET ACTIVE SIGNAL HIGH
                    active_lasers_r[gi]     <= TRUE;
                end 
                else
                    laser_st_r[gi] <= LASER_IDLE;   
            end 
            LASER_ACTIVE : begin 
                if (playerLaser_impact_r[gi]) begin     // if laser contacted bot, end laser display
                    laser_st_r[gi] <= LASER_DONE;
                end
                else begin 
                    if(frameRefresh_i) begin            // update position at frame refresh
                        laser_seq_timer_r[gi] <= laser_seq_timer_r[gi] + 1;
    
                        if(laser_x_r[gi] >= MAX_X_CNT) 
                            laser_st_r[gi]  <= LASER_DONE;    
                            
                        else begin                    
                            laser_x_r[gi]   <= (rvs_i) && (laser_dir_r[gi] == DIR_FWD) ? laser_x_r[gi] + LASER_X_INCR + SCROLL_X_INCR : 
                                               (fwd_i) && (laser_dir_r[gi] == DIR_RVS) ? laser_x_r[gi] - LASER_X_INCR - SCROLL_X_INCR :
                                                          (laser_dir_r[gi] == DIR_FWD) ? laser_x_r[gi] + LASER_X_INCR : laser_x_r[gi] - LASER_X_INCR;
                            laser_st_r[gi]  <= LASER_ACTIVE;                                                   
                        end 
                    end 
                end     
            end
            LASER_DONE : begin 
                laser_st_r[gi]              <= LASER_IDLE;   
                active_lasers_r[gi]         <= FALSE;  
                 
            end 
            default : begin 
                laser_st_r[gi]              <= LASER_IDLE;
                laser_dir_r[gi]             <= player_dir_i;
                laser_seq_timer_r[gi]       <= 0;   
                laser_y_r[gi]               <= player_y_i + LASER_Y_OFFSET;                
                laser_x_r[gi]               <= (player_dir_i == DIR_FWD) ? player_x_i + LASER_X_F_OFFSET : player_x_i - LASER_X_R_OFFSET;
                
            end 
        endcase 
    end 
end     

///////////////////////////////////
// LASER DISPLAY - DUPLICATE FOR N LASERS
assign laser_offset_w[gi] = (laser_seq_timer_r[gi] == 2) ? LASER_XY : 0;


assign laser_col_w[gi] = pix_x - laser_x_r[gi];
assign laser_row_w[gi] = pix_y - laser_y_r[gi] + laser_offset_w[gi];

assign playerLaser_active_w[gi] = (laser_st_r[gi] == LASER_ACTIVE) &&
                                ((pix_x >= laser_x_r[gi]) && (pix_x < (laser_x_r[gi] + LASER_XY)) &&
                                 (pix_y >= laser_y_r[gi]) && (pix_y < (laser_y_r[gi] + LASER_XY)));                      
end
endgenerate 
//////////////////////////////////////////////////////////////////////
// BOT LASERS  
reg[7:0] test_sig = 0;

generate 
genvar gii;
for (gii=0; gii<=(MAX_BOT_LASERS-1); gii=gii+1) begin : GEN_BOT

always @ (posedge clk_i) begin : BOT_LASER_FSM_
    if(rst_i) begin 
        bot_laser_st_r[gii]              <= LASER_IDLE;
        bot_laser_dir_r[gii]             <= DIR_FWD;
        bot_laser_seq_timer_r[gii]       <= 0;
        bot_active_lasers_r[gii]         <= 0;
        bot_laser_moves_r[gii]              <= 0;
        botLaserStart[gii]                  <= 0;
        bot_laser_move_lim_r[gii]       <= 0;
    end 
    else begin 
        case(bot_laser_st_r[gii])
            LASER_IDLE : begin
                bot_laser_seq_timer_r[gii] <= 0;
                 
                if (bot_laser_en_r[gii]) begin 
                    bot_laser_st_r[gii]                         <= LASER_SETUP_0;       // calculate starting values                  
                    bot_laser_seq_timer_r[gii]                  <= 0;       
                    bot_laser_y0_r[gii]                         <= bot_latch_y_r;       // start y
                    bot_laser_x0_r[gii]                         <= bot_latch_x_r;       // start x 
                    bot_laser_y1_r[gii]                         <= player_y_i + 30;     // aim for approx center of player     
                    bot_laser_x1_r[gii]                         <= player_x_i;// + 30;
                    bot_laser_y_curr_r[gii]                     <= bot_latch_y_r;       // current y 
                    bot_laser_x_curr_r[gii]                     <= bot_latch_x_r;       // current x 
                    bot_active_lasers_r[gii]                    <= TRUE;                // activate laser 
                    bot_laser_moves_r[gii]                      <= 0;                   // start with loop counter at 0
                    botLaserStart[gii]                          <= FALSE;               
                                
                end             
                else begin          
                    bot_laser_st_r[gii]                         <= LASER_IDLE;   
                    bot_active_lasers_r[gii]                    <= FALSE;
                end    
            end 
            LASER_ACTIVE : begin 
                    // to utilize the line-drawing algorithm while also animating the bot lasers at a decent speed,
                    // the algorithm is run several times at frame refresh to move the laser by several pixels per frame
                    // 
                    // the number of loop iterations (bot_laser_move_lim_r) is increased if the screen is actively scrolling 
                    bot_active_lasers_r[gii]                    <= TRUE;
                            
                    if(frameRefresh_i) begin                    // update position at frame refresh
                        bot_laser_move_lim_r[gii]               <= (fwd_i || rvs_i) ? BOT_LASER_INC + SCROLL_X_INCR : BOT_LASER_INC;    // increase loop limit if screen scrolling 
                        bot_laser_seq_timer_r[gii]              <= bot_laser_seq_timer_r[gii] + 1;  // sequence timer used to animate the pulsing of the laser 
                        botLaserStart[gii]                      <= TRUE ;                           // laserStart is the signal that allows the loop to run 
                        bot_laser_st_r[gii]                     <= LASER_ACTIVE; 
                    end
                    if(botLaserStart[gii]) begin                                            // loop while laserStart is true 
                        if((bot_laser_dir_r[gii]  && (bot_laser_x_curr_r[gii] >= bot_laser_x1_r[gii])) ||           // if x coordinate destination is reached/exceeded, go to next state  
                           (~bot_laser_dir_r[gii] && (bot_laser_x_curr_r[gii] <= bot_laser_x1_r[gii]))) begin
                            bot_laser_moves_r[gii]              <= 0;
                            botLaserStart[gii]                  <= FALSE;
                            bot_laser_st_r[gii]                 <= LASER_DONE;    
                        end    
                        else begin                                                          // loop 
                            if (bot_laser_moves_r[gii] >= bot_laser_move_lim_r[gii]) begin  // loop limit reached, stop until next frame 
                                botLaserStart[gii]              <= FALSE;
                                bot_laser_st_r[gii]             <= LASER_ACTIVE; 
                                bot_laser_moves_r[gii]          <= 0;                           
                            end 
                            else begin 
                                botLaserStart[gii]              <= TRUE;                            // maintain laserStart 
                                bot_laser_st_r[gii]             <= LASER_ACTIVE;                       // maintain state 
                                bot_laser_moves_r[gii]          <= bot_laser_moves_r[gii] + 1;       // increment loop counter 
                                // increment x and y coordinates 
                                if (bot_laser_movx_r[gii] && bot_laser_movy_r[gii]) begin
                                    bot_laser_x_curr_r[gii]     <= (bot_laser_dir_r[gii]) ? bot_laser_x_curr_r[gii] + 1 : 
                                                                                            bot_laser_x_curr_r[gii] - 1;
                                    bot_laser_y_curr_r[gii]     <= (bot_laser_y0_r[gii] < bot_laser_y1_r[gii]) ? bot_laser_y_curr_r[gii] + 1 : 
                                                                                                                 bot_laser_y_curr_r[gii] - 1; 
                                    bot_laser_err_r[gii]        <= bot_laser_err_r[gii] + bot_laser_dx_r[gii] + bot_laser_dy_r[gii];
                                end
                                // increment x coordinate 
                                else if (bot_laser_movx_r[gii]) begin
                                    bot_laser_x_curr_r[gii]     <= (bot_laser_dir_r[gii]) ? bot_laser_x_curr_r[gii]  + 1 : 
                                                                                            bot_laser_x_curr_r[gii]  - 1;
                                    bot_laser_err_r[gii]        <= bot_laser_err_r[gii] + bot_laser_dy_r[gii];
                                end
                                // increment y coordinate 
                                else if (bot_laser_movy_r[gii]) begin
                                    bot_laser_y_curr_r[gii]     <= (bot_laser_y0_r[gii] < bot_laser_y1_r[gii]) ? bot_laser_y_curr_r[gii] + 1 : 
                                                                                                                 bot_laser_y_curr_r[gii] - 1; 
                                    bot_laser_err_r[gii]        <= bot_laser_err_r[gii] + bot_laser_dx_r[gii];
                                end
                                // laser moved out of scope or reached destination, end sequence 
                                else begin 
                                    bot_laser_st_r[gii]         <= LASER_DONE; 
                                end 

                            end                                                  
                        end 
                    end     
            end
            LASER_DONE : begin 
                bot_laser_moves_r[gii]                          <= 0;
                bot_laser_seq_timer_r[gii]                      <= 0; 
                botLaserStart[gii]                              <= FALSE;
                bot_laser_st_r[gii]                             <= LASER_IDLE;   
                bot_active_lasers_r[gii]                        <= FALSE;  
                bot_laser_move_lim_r[gii]                       <= 0; 
            end           
            LASER_SETUP_0 : begin 
                // calculate dx, dy, direction
                bot_laser_st_r[gii]                             <= LASER_SETUP_1;  
                bot_laser_dir_r[gii]                            <= (bot_laser_x0_r[gii] < bot_laser_x1_r[gii]) ? 1 : 0;
                bot_laser_dx_r[gii]                             <= (bot_laser_x0_r[gii] < bot_laser_x1_r[gii]) ? bot_laser_x1_r[gii] - bot_laser_x0_r[gii] : bot_laser_x0_r[gii] - bot_laser_x1_r[gii];
                bot_laser_dy_r[gii]                             <= (bot_laser_y0_r[gii] < bot_laser_y1_r[gii]) ? bot_laser_y1_r[gii] - bot_laser_y0_r[gii] : bot_laser_y0_r[gii] - bot_laser_y1_r[gii];
                
            end 
            LASER_SETUP_1 : begin 
                // calculate starting error 
                bot_laser_st_r[gii]                             <= LASER_ACTIVE;
                bot_laser_err_r[gii]                            <= bot_laser_dx_r[gii] + bot_laser_dy_r[gii];   
            end 
            default : begin 
                bot_laser_st_r[gii]                             <= LASER_IDLE;             
                bot_laser_seq_timer_r[gii]                      <= 0;   
                bot_active_lasers_r[gii]                        <= FALSE;
                
            end 
        endcase       
    end 
end

always @(*) begin
    bot_laser_movx_r[gii] = (2*bot_laser_err_r[gii] >=  bot_laser_dy_r[gii]);   // move in x direction 
    bot_laser_movy_r[gii] = (2*bot_laser_err_r[gii] <=  bot_laser_dx_r[gii]);   // move in y direction 
end     
 
assign bot_laser_offset_w[gii] = (bot_laser_seq_timer_r[gii] < 15) ? 8 : 0;
assign bot_laser_col_w[gii] = pix_x - bot_laser_x_curr_r[gii];
assign bot_laser_row_w[gii] = pix_y - bot_laser_y_curr_r[gii] + bot_laser_offset_w[gii];

assign botLaser_active_w[gii] = (bot_laser_st_r[gii] == LASER_ACTIVE) &&
                                ((pix_x >= bot_laser_x_curr_r[gii]) && (pix_x < (bot_laser_x_curr_r[gii] + 8)) &&
                                 (pix_y >= bot_laser_y_curr_r[gii]) && (pix_y < (bot_laser_y_curr_r[gii] + 8))); 
end                                 
endgenerate 
//////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////
// ENABLE THE FIRST AVAILABLE LASER CONTROL BLOCK

always @ (posedge clk_i) begin
    if(rst_i) begin 
        laser_en_r = 0;
    end
    else begin 
        laser_en_r <= 0;
        if (fire_i) begin 
            if (~active_lasers_r[0]) begin
                laser_en_r [0] <= TRUE;
            end
            else if (~active_lasers_r[1]) begin
                laser_en_r [1] <= TRUE;
            end
            else if (~active_lasers_r[2]) begin
                laser_en_r [2] <= TRUE;
            end
            else if (~active_lasers_r[3]) begin
                laser_en_r [3] <= TRUE;
            end
            else if (~active_lasers_r[4]) begin
                laser_en_r [4] <= TRUE;
            end
            else if (~active_lasers_r[5]) begin
                laser_en_r [5] <= TRUE;
            end
            else if (~active_lasers_r[6]) begin
                laser_en_r [6] <= TRUE;
            end
            else if (~active_lasers_r[7]) begin
                laser_en_r [7] <= TRUE;
            end
            else if (~active_lasers_r[8]) begin
                laser_en_r [8] <= TRUE;
            end
            else if (~active_lasers_r[9]) begin
                laser_en_r [9] <= TRUE;
            end
            else if (~active_lasers_r[10]) begin
                laser_en_r [10] <= TRUE;
            end 
            else if (~active_lasers_r[11]) begin
                laser_en_r [11] <= TRUE;
            end
            else if (~active_lasers_r[12]) begin
                laser_en_r [12] <= TRUE;
            end
            else if (~active_lasers_r[13]) begin
                laser_en_r [13] <= TRUE;
            end
            else if (~active_lasers_r[14]) begin
                laser_en_r [14] <= TRUE;
            end
            else if (~active_lasers_r[15]) begin
                laser_en_r [15] <= TRUE;
            end                
            else
                laser_en_r <= 0;
        end     
    end    
end  
///////////////////////////////////
// select rom address based on active laser sprite
always @(posedge clk_i) begin
    if(playerLaser_active_w[0]) begin
        playerLaser_addr_r <= (laser_dir_r[0] == DIR_RVS) ? {laser_row_w[0], ~laser_col_w[0]} :
                                                            {laser_row_w[0],  laser_col_w[0]};               
    end
    else if(playerLaser_active_w[1]) begin
        playerLaser_addr_r <= (laser_dir_r[1] == DIR_RVS) ? {laser_row_w[1], ~laser_col_w[1]} :
                                                            {laser_row_w[1],  laser_col_w[1]};               
    end
    else if(playerLaser_active_w[2]) begin
        playerLaser_addr_r <= (laser_dir_r[2] == DIR_RVS) ? {laser_row_w[2], ~laser_col_w[2]} :
                                                            {laser_row_w[2],  laser_col_w[2]};               
    end
    else if(playerLaser_active_w[3]) begin
        playerLaser_addr_r <= (laser_dir_r[3] == DIR_RVS) ? {laser_row_w[3], ~laser_col_w[3]} :
                                                            {laser_row_w[3],  laser_col_w[3]};               
    end 
    else if(playerLaser_active_w[4]) begin
        playerLaser_addr_r <= (laser_dir_r[4] == DIR_RVS) ? {laser_row_w[4], ~laser_col_w[4]} :
                                                            {laser_row_w[4],  laser_col_w[4]};               
    end 
    else if(playerLaser_active_w[5]) begin
        playerLaser_addr_r <= (laser_dir_r[5] == DIR_RVS) ? {laser_row_w[5], ~laser_col_w[5]} :
                                                            {laser_row_w[5],  laser_col_w[5]};               
    end 
    else if(playerLaser_active_w[6]) begin
        playerLaser_addr_r <= (laser_dir_r[6] == DIR_RVS) ? {laser_row_w[6], ~laser_col_w[6]} :
                                                            {laser_row_w[6],  laser_col_w[6]};               
    end 
    else if(playerLaser_active_w[7]) begin
        playerLaser_addr_r <= (laser_dir_r[7] == DIR_RVS) ? {laser_row_w[7], ~laser_col_w[7]} :
                                                            {laser_row_w[7],  laser_col_w[7]};               
    end     
    else if(playerLaser_active_w[8]) begin
        playerLaser_addr_r <= (laser_dir_r[8] == DIR_RVS) ? {laser_row_w[8], ~laser_col_w[8]} :
                                                            {laser_row_w[8],  laser_col_w[8]};               
    end  
    else if(playerLaser_active_w[9]) begin
        playerLaser_addr_r <= (laser_dir_r[9] == DIR_RVS) ? {laser_row_w[9], ~laser_col_w[9]} :
                                                            {laser_row_w[9],  laser_col_w[9]};               
    end      
    else if(playerLaser_active_w[10]) begin
        playerLaser_addr_r <= (laser_dir_r[10] == DIR_RVS) ? {laser_row_w[10], ~laser_col_w[10]} :
                                                            {laser_row_w[10],  laser_col_w[10]};               
    end      
    else if(playerLaser_active_w[11]) begin
        playerLaser_addr_r <= (laser_dir_r[11] == DIR_RVS) ? {laser_row_w[11], ~laser_col_w[11]} :
                                                            {laser_row_w[11],  laser_col_w[11]};               
    end      
    else if(playerLaser_active_w[12]) begin
        playerLaser_addr_r <= (laser_dir_r[12] == DIR_RVS) ? {laser_row_w[12], ~laser_col_w[12]} :
                                                            {laser_row_w[12],  laser_col_w[12]};               
    end  
    else if(playerLaser_active_w[13]) begin
        playerLaser_addr_r <= (laser_dir_r[13] == DIR_RVS) ? {laser_row_w[13], ~laser_col_w[13]} :
                                                            {laser_row_w[13],  laser_col_w[13]};               
    end  
    else if(playerLaser_active_w[14]) begin
        playerLaser_addr_r <= (laser_dir_r[14] == DIR_RVS) ? {laser_row_w[14], ~laser_col_w[14]} :
                                                            {laser_row_w[14],  laser_col_w[14]};               
    end  
    else if(playerLaser_active_w[15]) begin
        playerLaser_addr_r <= (laser_dir_r[15] == DIR_RVS) ? {laser_row_w[15], ~laser_col_w[15]} :
                                                            {laser_row_w[15],  laser_col_w[15]};               
    end      
    else begin
        playerLaser_addr_r <= 0;
    end

end 

integer i;
always @ (posedge clk_i) begin : BOT_ENABLE
    if(rst_i) begin
        bot_laser_en_r              <= 0;
        bot_fire_i_prev_r   <= 0;
        bot_latch_x_r   <= 0;
        bot_latch_y_r   <= 0;
    end 
    else begin
        bot_fire_i_prev_r <= bot_fire_i;
        bot_laser_en_r  <= 0;
        bot_latch_x_r   <= bot_x_i;
        bot_latch_y_r   <= bot_y_i;
        
        if (bot_fire_w) begin 
            if (~bot_active_lasers_r[0]) begin
                bot_laser_en_r [0] <= TRUE;   
            end    
            else if (~bot_active_lasers_r[1]) begin
                bot_laser_en_r [1] <= TRUE;
            end 
            else if (~bot_active_lasers_r[2]) begin
                bot_laser_en_r [2] <= TRUE;
            end 
            else if (~bot_active_lasers_r[3]) begin
                bot_laser_en_r [3] <= TRUE;
            end 
            else if (~bot_active_lasers_r[4]) begin
                bot_laser_en_r [4] <= TRUE;
            end 
            else if (~bot_active_lasers_r[5]) begin
                bot_laser_en_r [5] <= TRUE;
            end 
            else if (~bot_active_lasers_r[6]) begin
                bot_laser_en_r [6] <= TRUE;
            end 
            else if (~bot_active_lasers_r[7]) begin
                bot_laser_en_r [7] <= TRUE;
            end 
            else if (~bot_active_lasers_r[8]) begin
                bot_laser_en_r [8] <= TRUE;
            end 
            else if (~bot_active_lasers_r[9]) begin
                bot_laser_en_r [9] <= TRUE;
            end 
            else if (~bot_active_lasers_r[10]) begin
                bot_laser_en_r [10] <= TRUE;
            end 
            else if (~bot_active_lasers_r[11]) begin
                bot_laser_en_r [11] <= TRUE;
            end 
            else if (~bot_active_lasers_r[12]) begin
                bot_laser_en_r [12] <= TRUE;
            end 
            else if (~bot_active_lasers_r[13]) begin
                bot_laser_en_r [13] <= TRUE;
            end 
            else if (~bot_active_lasers_r[14]) begin
                bot_laser_en_r [14] <= TRUE;
            end 
            else if (~bot_active_lasers_r[15]) begin
                bot_laser_en_r [15] <= TRUE;
            end 
            else if (~bot_active_lasers_r[16]) begin
                bot_laser_en_r [16] <= TRUE;
            end 
            else if (~bot_active_lasers_r[17]) begin
                bot_laser_en_r [17] <= TRUE;
            end 
            else if (~bot_active_lasers_r[18]) begin
                bot_laser_en_r [18] <= TRUE;
            end 
            else if (~bot_active_lasers_r[19]) begin
                bot_laser_en_r [19] <= TRUE;
            end 
            else if (~bot_active_lasers_r[20]) begin
                bot_laser_en_r [20] <= TRUE;
            end 
            else if (~bot_active_lasers_r[21]) begin
                bot_laser_en_r [21] <= TRUE;
            end 
            else if (~bot_active_lasers_r[22]) begin
                bot_laser_en_r [22] <= TRUE;
            end 
            else if (~bot_active_lasers_r[23]) begin
                bot_laser_en_r [23] <= TRUE;
            end 
            else if (~bot_active_lasers_r[24]) begin
                bot_laser_en_r [24] <= TRUE;
            end 
            else if (~bot_active_lasers_r[25]) begin
                bot_laser_en_r [25] <= TRUE;
            end 
            else if (~bot_active_lasers_r[26]) begin
                bot_laser_en_r [26] <= TRUE;
            end 
            else if (~bot_active_lasers_r[27]) begin
                bot_laser_en_r [27] <= TRUE;
            end 
            else if (~bot_active_lasers_r[28]) begin
                bot_laser_en_r [28] <= TRUE;
            end 
            else if (~bot_active_lasers_r[29]) begin
                bot_laser_en_r [29] <= TRUE;
            end 
            else if (~bot_active_lasers_r[30]) begin
                bot_laser_en_r [30] <= TRUE;
            end 
            else if (~bot_active_lasers_r[31]) begin
                bot_laser_en_r [31] <= TRUE;
            end 
        end
        
        if(botLaser_active_w[0]) begin
            botLaser_addr_r <= {bot_laser_row_w[0], bot_laser_col_w[0]};        
        end 
        else if(botLaser_active_w[1]) begin
            botLaser_addr_r <= {bot_laser_row_w[1], bot_laser_col_w[1]};
        end 
        else if(botLaser_active_w[2]) begin
            botLaser_addr_r <= {bot_laser_row_w[2], bot_laser_col_w[2]};
        end 
        else if(botLaser_active_w[3]) begin
            botLaser_addr_r <= {bot_laser_row_w[3], bot_laser_col_w[3]};
        end 
        else if(botLaser_active_w[4]) begin
            botLaser_addr_r <= {bot_laser_row_w[4], bot_laser_col_w[4]};
        end 
        else if(botLaser_active_w[5]) begin
            botLaser_addr_r <= {bot_laser_row_w[5], bot_laser_col_w[5]};
        end 
        else if(botLaser_active_w[6]) begin
            botLaser_addr_r <= {bot_laser_row_w[6], bot_laser_col_w[6]};
        end 
        else if(botLaser_active_w[7]) begin
            botLaser_addr_r <= {bot_laser_row_w[7], bot_laser_col_w[7]};
        end
        else if(botLaser_active_w[8]) begin
            botLaser_addr_r <= {bot_laser_row_w[8], bot_laser_col_w[8]};
        end 
        else if(botLaser_active_w[9]) begin
            botLaser_addr_r <= {bot_laser_row_w[9], bot_laser_col_w[9]};
        end 
        else if(botLaser_active_w[10]) begin
            botLaser_addr_r <= {bot_laser_row_w[10], bot_laser_col_w[10]};
        end 
        else if(botLaser_active_w[11]) begin
            botLaser_addr_r <= {bot_laser_row_w[11], bot_laser_col_w[11]};
        end 
        else if(botLaser_active_w[12]) begin
            botLaser_addr_r <= {bot_laser_row_w[12], bot_laser_col_w[12]};
        end 
        else if(botLaser_active_w[13]) begin
            botLaser_addr_r <= {bot_laser_row_w[13], bot_laser_col_w[13]};
        end 
        else if(botLaser_active_w[14]) begin
            botLaser_addr_r <= {bot_laser_row_w[14], bot_laser_col_w[14]};
        end 
        else if(botLaser_active_w[15]) begin
            botLaser_addr_r <= {bot_laser_row_w[15], bot_laser_col_w[15]};
        end 
        else if(botLaser_active_w[16]) begin
            botLaser_addr_r <= {bot_laser_row_w[16], bot_laser_col_w[16]};
        end 
        else if(botLaser_active_w[17]) begin
            botLaser_addr_r <= {bot_laser_row_w[17], bot_laser_col_w[17]};
        end 
        else if(botLaser_active_w[18]) begin
            botLaser_addr_r <= {bot_laser_row_w[18], bot_laser_col_w[18]};
        end 
        else if(botLaser_active_w[19]) begin
            botLaser_addr_r <= {bot_laser_row_w[19], bot_laser_col_w[19]};
        end 
        else if(botLaser_active_w[20]) begin
            botLaser_addr_r <= {bot_laser_row_w[20], bot_laser_col_w[20]};
        end 
        else if(botLaser_active_w[21]) begin
            botLaser_addr_r <= {bot_laser_row_w[21], bot_laser_col_w[21]};
        end 
        else if(botLaser_active_w[22]) begin
            botLaser_addr_r <= {bot_laser_row_w[22], bot_laser_col_w[22]};
        end 
        else if(botLaser_active_w[23]) begin
            botLaser_addr_r <= {bot_laser_row_w[23], bot_laser_col_w[23]};
        end 
        else if(botLaser_active_w[24]) begin
            botLaser_addr_r <= {bot_laser_row_w[24], bot_laser_col_w[24]};
        end 
        else if(botLaser_active_w[25]) begin
            botLaser_addr_r <= {bot_laser_row_w[25], bot_laser_col_w[25]};
        end 
        else if(botLaser_active_w[26]) begin
            botLaser_addr_r <= {bot_laser_row_w[26], bot_laser_col_w[26]};
        end 
        else if(botLaser_active_w[27]) begin
            botLaser_addr_r <= {bot_laser_row_w[27], bot_laser_col_w[27]};
        end 
        else if(botLaser_active_w[28]) begin
            botLaser_addr_r <= {bot_laser_row_w[28], bot_laser_col_w[28]};
        end 
        else if(botLaser_active_w[29]) begin
            botLaser_addr_r <= {bot_laser_row_w[29], bot_laser_col_w[29]};
        end 
        else if(botLaser_active_w[30]) begin
            botLaser_addr_r <= {bot_laser_row_w[30], bot_laser_col_w[30]};
        end 
        else if(botLaser_active_w[31]) begin
            botLaser_addr_r <= {bot_laser_row_w[31], bot_laser_col_w[31]};        
        end
        else begin
            botLaser_addr_r <= 0;
        end        
    end 
end 

assign bot_fire_w = bot_fire_i & ~bot_fire_i_prev_r;

assign botLaser_active_o    = (botLaser_color != GRN) ? |botLaser_active_w : FALSE;  
assign playerLaser_active_o = (playerLaser_color != GRN) ? |playerLaser_active_w : FALSE;  	
assign color_o 		= |playerLaser_active_w ? playerLaser_color : 
                      |botLaser_active_w ? botLaser_color : GRN;
assign test_o = bot_active_lasers_r[7:0];	
endmodule
