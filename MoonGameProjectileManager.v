`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 09/10/2023 
// Design Name: 
// Module Name: MoonGameProjectileManager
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
    
	output playerLaser_active_o, test_o,
    output [11:0] color_o
	
    );

localparam LASER_XY 	= 16;
localparam LASER_X_INCR = 4;
localparam LASER_IDLE   = 2'b00,
           LASER_ACTIVE = 2'b01,
           LASER_DONE   = 2'b10;         


localparam DIR_FWD  = 1,
           DIR_RVS  = 0;
//////////////////////////////////////////////////////////////////////////////////
localparam  LASER_X_F_OFFSET= 54,
            LASER_X_R_OFFSET= 7,
            LASER_Y_OFFSET  = 17;
           
reg [1:0] laser_st_r[MAX_PLAYER_LASERS-1:0];//         = LASER_IDLE;      
reg [1:0]laser_seq_timer_r[MAX_PLAYER_LASERS-1:0];//   = 0;
reg laser_dir_r[MAX_PLAYER_LASERS-1:0];//              = DIR_FWD;     
reg[9:0]  laser_x_r[MAX_PLAYER_LASERS-1:0],//          = 0, 
          laser_y_r[MAX_PLAYER_LASERS-1:0];//          = 0; 
               
wire[3:0] laser_col_w[MAX_PLAYER_LASERS-1:0];
wire[4:0] laser_row_w[MAX_PLAYER_LASERS-1:0], 
          laser_offset_w[MAX_PLAYER_LASERS-1:0];
reg [MAX_PLAYER_LASERS-1:0] active_lasers_r = 0, 
                            laser_en_r = 0;          
wire [MAX_PLAYER_LASERS-1:0]playerLaser_active_w;           
reg[8:0] playerLaser_addr_r;

wire[11:0] playerLaser_color;   

  

///////////////////////////////////
// ROMS 
///////////////////////////////////
playerLaser_rom P_LASER_ROM (.clk_i(clk_i), .addr(playerLaser_addr_r), .color_o(playerLaser_color));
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

                    
always @ (posedge clk_i) begin
    if(rst_i) begin 
        laser_st_r[gi]        <= LASER_IDLE;
        laser_dir_r[gi]       <= DIR_FWD;
        laser_x_r[gi]         <= player_x_i + LASER_X_F_OFFSET;
        laser_y_r[gi]         <= player_y_i + LASER_Y_OFFSET;
        laser_seq_timer_r[gi] <= 0;
        active_lasers_r[gi]   <= 0;
        
    end 
    else begin 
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
                if(frameRefresh_i) begin
                    laser_seq_timer_r[gi] <= laser_seq_timer_r[gi] + 1;

                    if(laser_x_r[gi] >= MAX_X_CNT) 
                        laser_st_r[gi] <= LASER_DONE;     
                    else begin                    
                        laser_x_r[gi] <= (rvs_i) && (laser_dir_r[gi] == DIR_FWD) ? laser_x_r[gi] + LASER_X_INCR + SCROLL_X_INCR : 
                                        (fwd_i) && (laser_dir_r[gi] == DIR_RVS) ? laser_x_r[gi] - LASER_X_INCR - SCROLL_X_INCR :
                                                                      (laser_dir_r[gi] == DIR_FWD) ? laser_x_r[gi] + LASER_X_INCR : laser_x_r[gi] - LASER_X_INCR;
                        laser_st_r[gi] <= LASER_ACTIVE;
                    end 
                end 
            end
            LASER_DONE : begin 
                laser_st_r[gi] <= LASER_IDLE;   
                active_lasers_r[gi]     <= FALSE;            
            end 
            default : begin 
                laser_st_r[gi]          <= LASER_IDLE;
                laser_dir_r[gi]         <= player_dir_i;
                laser_seq_timer_r[gi]   <= 0;   
                laser_y_r[gi]           <= player_y_i + LASER_Y_OFFSET;                
                laser_x_r[gi]           <= (player_dir_i == DIR_FWD) ? player_x_i + LASER_X_F_OFFSET : player_x_i - LASER_X_R_OFFSET;
                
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

assign test_o = laser_st_r[1] == LASER_ACTIVE ? 1 : 0;
assign playerLaser_active_o = (playerLaser_color != GRN) ? |playerLaser_active_w : FALSE;  	
assign color_o 		= |playerLaser_active_w ? playerLaser_color : GRN;
	
endmodule
