//`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/15/2025 06:40:38 AM
// Design Name: 
// Module Name: MoonGameMapParams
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
    
parameter MAX_X_CNT         = 639,  // maximum screen pixel x address   
parameter MAX_Y_CNT         = 479,  // maximum screen pixel y address

//////////////////////////
//-- GAME STATES
parameter MG_STATEBITS      = 4,

parameter MG_INIT               = 4'b0000,
parameter MG_SPLASH_SCRN        = 4'b0001, 
parameter MG_MSG_SCRN           = 4'b0010, 
parameter MG_LEVEL_TEXT         = 4'b0011,
parameter MG_PLAY_LEVEL         = 4'b0100, 
parameter MG_PLAY_LEVEL_2       = 4'b0101, 
parameter MG_PLAY_LEVEL_3       = 4'b0110, 
parameter MG_LEVEL_TRANSITION   = 4'b0111, 
parameter MG_LEVEL_LOADING      = 4'b1000, 
parameter MG_PLAYERWIN          = 4'b1001, 
parameter MG_PLAYERLOST         = 4'b1010,  
parameter MG_GAMEOVER           = 4'b1011,  


//////////////////////////
//-- DEFAULT COLORS 
parameter GRN 		        = 12'h0F0,
parameter BLACK            = 0,  
parameter BLUE             = 12'b0000_0000_1111,
parameter WHITE            = 12'b1111_1111_1111,
parameter RED              = 12'b1111_0000_0000,
parameter LIGHT_RED        = 12'b1100_0000_0000,
parameter MED_RED          = 12'b1110_0000_0000,
parameter PURPLE           = 12'b1010_0100_1010,
parameter LIGHT_GRN        = 12'b1000_1110_1100,
/////////////////////////
parameter DIFF_EASY        = 0,
parameter DIFF_HARD        = 1,
/////////////////////////
parameter startMsgX        = 166,
parameter startMsgY        = 335,
parameter moonTextX        = 300,
parameter moonTextY        = 24,
/////////////////////////
parameter DIR_FWD          = 1,
parameter DIR_RVS          = 0,
parameter TRUE             = 1,
parameter FALSE            = 0,

parameter PLAYER_FRONT_OFFSET = 33,
parameter MAX_PLAYER_LASERS = 16,
parameter PLAYER_MAX_DAMAGE = 5,

//////////////////////////
//-- MOONBOTS 
parameter MBOT_XY           = 64,
parameter BOT_Y_OFFSET      = 64-3,
parameter MBOT_X_INIT_OFFSET= 8,
parameter MAX_BOT_CNT       = 32,
parameter MAX_BOT_CNT_BITS  = 8,
parameter MAX_BOTS_PER_FRAME= 8
