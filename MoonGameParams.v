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

parameter MG_INIT           = 3'b000,
parameter MG_SPLASH_SCRN    = 3'b001, 
parameter MG_MSG_SCRN       = 3'b010, 
parameter MG_PLAY_LEVEL     = 3'b011,
parameter MG_BOSS_LEVEL     = 3'b100,
parameter MG_PLAYERWIN      = 3'b101, 
parameter MG_PLAYERLOST     = 3'b110,  
parameter MG_GAMEOVER       = 3'b111,


//////////////////////////
//-- DEFAULT COLORS 
parameter GRN 		        = 12'h0F0,
parameter BLACK            = 0,  
parameter BLUE             = 12'b0000_0000_1111,
parameter WHITE            = 12'b1111_1111_1111,
parameter RED              = 12'b1111_0000_0000,
parameter PURPLE           = 12'b1010_0100_1010,
parameter LIGHT_GRN        = 12'b100011101100,
/////////////////////////
/////////////////////////
parameter startMsgX        = 166,
parameter startMsgY        = 335,
parameter moonTextX        = 300,
parameter moonTextY        = 8,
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
