`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/24/2023 06:13:21 PM
// Design Name: 
// Module Name: MoonGamePlayerEngine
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


module MoonGameProjectileManager #(
                              `include "MoonGameParams.v"
                              ,
                              `include "MoonGameMapParams.v"
                              )
    (
    input clk_i, rst_i, fwd_i, rvs_i,
    input frameRefresh_i, player_dir_i, fire_i,
    input [10:0] pix_x, pix_y, 
    input [9:0]player_x_i, player_y_i,
    
	output playerLaser_active_o,
    output [11:0] color_o
	
    );

localparam LASER_XY 	= 16;
localparam LASER_X_INCR = 4;
localparam LASER_IDLE   = 2'b00,
           LASER_ACTIVE = 2'b01,
           LASER_DONE   = 2'b10;
           
localparam MAX_PLAYER_LASERS = 1;           


localparam DIR_FWD  = 1,
           DIR_RVS  = 0;
//////////////////////////////////////////////////////////////////////////////////
localparam  LASER_X_F_OFFSET= 54,
            LASER_X_R_OFFSET= 7,
            LASER_Y_OFFSET  = 17;
           
reg [1:0] laser_st_r = LASER_IDLE;      
reg [1:0]laser_seq_timer_r = 0;
reg laser_dir_r = DIR_FWD;     
reg[9:0]  laser_x_r = 0, laser_y_r = 0; 
               
wire[9:0] laser_x_w, laser_y_w;
wire[3:0] laser_col_w;
wire[4:0] laser_row_w, laser_offset_w;
wire[8:0] playerLaser_addr;

wire[11:0] playerLaser_color;   

wire playerLaser_active_w;   


///////////////////////////////////
///////////////////////////////////

///////////////////////////////////
// ROMS 
///////////////////////////////////
playerLaser_rom P_LASER_ROM (.clk_i(clk_i), .addr(playerLaser_addr), .color_o(playerLaser_color));

//////////////////////////////////////////////////////////////////////
// animate player laser 

always @ (posedge clk_i) begin
    if(rst_i) begin 
        laser_st_r       <= LASER_IDLE;
        laser_dir_r      <= DIR_FWD;
        laser_x_r        <= player_x_i + LASER_X_F_OFFSET;
        laser_y_r        <= player_y_i + LASER_Y_OFFSET;
        laser_seq_timer_r <= 0;
        
    end 
    else begin 
        case(laser_st_r)
            LASER_IDLE : begin
                laser_seq_timer_r <= 0;
                if (fire_i) begin 
                    laser_st_r          <= LASER_ACTIVE;
                    laser_dir_r         <= player_dir_i;
                    laser_seq_timer_r   <= 0;       
                    laser_y_r           <= player_y_i + LASER_Y_OFFSET;         
                    laser_x_r           <= (player_dir_i == DIR_FWD) ? player_x_i + LASER_X_F_OFFSET : player_x_i - LASER_X_R_OFFSET;

                end 
                else
                    laser_st_r <= LASER_IDLE;   
            end 
            LASER_ACTIVE : begin 
                if(frameRefresh_i) begin
                    laser_seq_timer_r <= laser_seq_timer_r + 1;

                    if(laser_x_r >= MAX_X_CNT) 
                        laser_st_r <= LASER_DONE;     
                    else begin                    
                        laser_x_r <= (rvs_i) && (laser_dir_r == DIR_FWD) ? laser_x_r + LASER_X_INCR + SCROLL_X_INCR : 
                                     (fwd_i) && (laser_dir_r == DIR_RVS) ? laser_x_r - LASER_X_INCR - SCROLL_X_INCR :
                                                                      (laser_dir_r == DIR_FWD) ? laser_x_r + LASER_X_INCR : laser_x_r - LASER_X_INCR;
                        laser_st_r <= LASER_ACTIVE;
                    end 
                end 
            end
            LASER_DONE : begin 
                laser_st_r <= LASER_IDLE;   
            
            end 
            default : begin 
                laser_st_r          <= LASER_ACTIVE;
                laser_dir_r         <= player_dir_i;
                laser_seq_timer_r   <= 0;   
                laser_y_r           <= player_y_i + LASER_Y_OFFSET;                
                laser_x_r           <= (player_dir_i == DIR_FWD) ? player_x_i + LASER_X_F_OFFSET : player_x_i - LASER_X_R_OFFSET;
                
            end 
        endcase 
    end 
end     

                    
///////////////////////////////////
// LASER DISPLAY
assign laser_offset_w = (laser_seq_timer_r == 2) ? LASER_XY : 0;

assign laser_x_w = laser_x_r;
assign laser_y_w = laser_y_r;

assign laser_col_w = pix_x - laser_x_w;
assign laser_row_w = pix_y - laser_y_w + laser_offset_w;

assign laser_active_w = (laser_st_r == LASER_ACTIVE) &&
                        ((pix_x >= laser_x_w) && (pix_x < (laser_x_w + LASER_XY)) &&
                         (pix_y >= laser_y_w) && (pix_y < (laser_y_w + LASER_XY))) &&
                         (playerLaser_color != GRN);
assign playerLaser_active_o = laser_active_w;                        
assign playerLaser_addr = (laser_dir_r == DIR_RVS) ? {(laser_row_w), ~laser_col_w} :
                                                     {(laser_row_w), laser_col_w};

///////////////////////////////////
	
assign color_o 		= laser_active_w ? playerLaser_color : GRN;
	
endmodule
