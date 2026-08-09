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


module MoonGamePlayerEngine #(
                              `include "MoonGameParams.v"
                              ,
                              `include "MoonGameMapParams.v"
                              )
    (
    input clk_i, rst_i,
    input frameRefresh_i, jump, fwd_i, rvs_i, fire_i, botLaser_active_i,
    input [3:0]surfaceActive_i,
    input [10:0] pix_x, pix_y, 
    input [MG_STATEBITS-1:0] gameState_i,    
    output [PLAYER_MAX_DAMAGE-1:0] damage_display_o,
    output fire_o, player_dir_o,
    output [9:0]player_x_o, player_y_o,
	output character_active_o, char_body, grounded_o,
    output [11:0] color_o
	
    );

localparam HEIGHT 	= 48;
localparam WIDTH 	= 64;
localparam CHAR_H 	= 44;
localparam LEG_W 	= 32; 
localparam LEG_H 	= 24;
localparam LEG_DX 	= 6;
localparam LEG_RVS  = 20;

localparam PLAYER_H = CHAR_H + LEG_H;

localparam CHAR_X_START = 127;
localparam CHAR_Y_START = 0;//291;

localparam state_LEVEL 	 = 2'b00;
localparam state_JUMPING = 2'b01;
localparam state_FALLING = 2'b10;

//////////////////////////////////////////////////////////////////////////////////
reg jump_prev;
wire jump_pulse;
reg[7:0] dy_counter = 0;
wire[3:0] fall_increment;

reg [4:0] walk_counter = 0;
reg walking = 0;

reg [10:0] tmp_ground = MAX_Y_CNT, 
           ground_r   = MAX_Y_CNT;
reg grounded_r;
assign grounded_o = grounded_r;
///////////////////////////////////
wire    char_active, char_body_w, char_disp, 
        leg_active, leg_disp;
wire[9:0]   charx_w, chary_w, 
            legx_w, legy_w, 
            foot_y;
            
wire[5:0] char_col;
wire[6:0] char_row;

reg [9:0] charx = CHAR_X_START, 
          chary;

wire[5:0] char_offset;
wire[12:0] char_addr;
wire[11:0] char_color, char_color_w; 

///////////////////////////////////
wire[9:0] legx;
wire[9:0] legy;

wire[4:0] leg_col;
wire[6:0] leg_row;
wire[7:0] leg_offset;

wire[11:0] leg_addr;
wire [11:0] leg_color, leg_color_w;

wire [10:0] foot_x_b, foot_x_f,
            foot_x_start_w, foot_x_stop_w;
///////////////////////////////////
localparam  WEAPON_IDLE     = 2'b00,
            WEAPON_FIRING   = 2'b01,
            WEAPON_RECOIL   = 2'b10;
localparam FLASH_X_OFFSET = 54,
           FLASH_Y_OFFSET = 17;
///////////////////////////////////  
// PLAYER DAMAGE REGS/WIRES          
localparam IMPACT_BIT   = 2;
reg[11:0] damage_color_r = 0;
reg [5:0] damage_timer_r = 0;    
reg       damage_flag_r = 0, damage_flag_prev_r;      
reg [3:0] damage_count_r = 0;  
reg [PLAYER_MAX_DAMAGE - 1:0] damage_display_r = 5'b11111;
wire damaged_w;
assign damaged_w = damage_flag_r & ~ damage_flag_prev_r;    // oneshot pulse when player is hit 
///////////////////////////////////

reg [1:0] weapon_st_r = WEAPON_IDLE, weapon_st_prev_r;      
reg [2:0] flash_seq_timer_r = 0;                   
wire[9:0] flash_x_w, flash_y_w;
wire[3:0] flash_col_w, flash_row_w;
wire[8:0] flash_addr_w;

wire [11:0] flash_color;   
reg[11:0] flash_color_r = 0;   

wire flash_active_w;   
///////////////////////////////////
reg[2:0] charstate_Curr, charstate_Next;
reg player_dir = DIR_FWD;

///////////////////////////////////
//  DAMAGE CONTROL 
//
///////////////////////////////////
always @ (posedge clk_i) begin 
    if(rst_i) begin
        damage_color_r      <= 0;
        damage_timer_r      <= 0; 
        damage_flag_r       <= 0; 
        damage_flag_prev_r  <= 0;
        damage_count_r      <= 0; 
        damage_display_r    <= 5'b11111;
        
    end
    else begin 
        damage_flag_prev_r <= damage_flag_r;                                            // store  current damage flag 
        
        damage_count_r <= (chary >= MAX_Y_CNT) ? PLAYER_MAX_DAMAGE  :                   // player has fallen, dead   
                          (damaged_w )         ? damage_count_r + 1 :                   // player shot, increment damage counter
                                                 damage_count_r;                        // maintain current damage counter 
                          
        damage_display_r <= (chary >= MAX_Y_CNT) ? 0 :                                  // player dead, clear the life counter on screen
                            (damaged_w )         ? damage_display_r >> 1 :              // player shot, right shift damage display register 
                                                   damage_display_r;                    // maintain current damage display counter  
                                                   
        if(character_active_o && botLaser_active_i) begin                                            
            damage_flag_r                   <= TRUE;                                    // player shot
            damage_timer_r                  <= 0;                                       // clear the damage display timer 
        end 
        else if (frameRefresh_i && damage_flag_r) begin                                 // check if player was hit during last frame 
            // animate character flashing when hit by a bot laser 
            damage_color_r [11:9] <=  (damage_timer_r & 4'b1000) ?  ~damage_color_r [11:9] : damage_color_r [11:9];
            damage_color_r [3:1] <=   (damage_timer_r & 4'b1000) ?  ~damage_color_r [3:1]  : damage_color_r [3:1];
            if(&damage_timer_r) begin
                damage_timer_r              <= 0;
                damage_flag_r               <= 0;
                damage_color_r              <= 0;
            end 
            else begin
                damage_timer_r              <= damage_timer_r + 1;               
            end         
        end 
        // if player is dead, animate as a ghost by altering color 
        if(damage_count_r == PLAYER_MAX_DAMAGE) begin 
            damage_color_r <= 12'b1010_1010_1010;
        end 
    end 
end 

///////////////////////////////////
// ROMS 
///////////////////////////////////
char_rom CR1 (.clk_i(clk_i), .addr(char_addr), .color_o(char_color));
leg_rom CR2 (.clk_i(clk_i), .addr(leg_addr), .color_o(leg_color));   
//////////////////////////////////////////////////////////////////////////////////
initial begin
	charstate_Curr <= state_LEVEL; 
	chary          <= CHAR_Y_START;
end  
//////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////
// STATE LOGIC
// FSM for vertical character movements
always @ (posedge clk_i) begin 
    if(rst_i) begin
        // reload map 
        charstate_Next <= state_LEVEL;  
		chary <= CHAR_Y_START;	
		dy_counter <= 0;		
    end
    else begin
		jump_prev <= jump;
        if((gameState_i != MG_PLAY_LEVEL)   || 
           (gameState_i != MG_PLAY_LEVEL_2) ||
           (gameState_i != MG_PLAY_LEVEL_3)) begin 
        // DETERMINE NEXT SPRITE ACTIONS WHEN FRAME IS REFRESHED
            if(frameRefresh_i == TRUE) begin
                if(fwd_i && !rvs_i)
                    player_dir <= DIR_FWD;
                else if (!fwd_i && rvs_i) 
                    player_dir <= DIR_RVS;
                else 
                    player_dir <= player_dir;
                    
                case(charstate_Curr) 
                    ///////////////////////////////////
                    state_LEVEL : begin      
                        if (grounded_r == FALSE) begin
                            charstate_Next <= state_FALLING;
                        end
                        else if(grounded_r && jump) begin
                            charstate_Next <= state_JUMPING;
                        end
    
                        else
                            charstate_Next <= state_LEVEL;				
                    end
                    ///////////////////////////////////
                    state_JUMPING : begin     
                        dy_counter	<= dy_counter + 1;
                        charstate_Next <= state_JUMPING;					
                        if (dy_counter < 8) begin
                            chary <= chary - 6;//4;
                        end
                        else if (dy_counter < 18) begin
                            chary <= chary - 4;//3;
                        end	
                        else if (dy_counter < 26) begin
                            chary <= chary - 2;
                        end	
                        else if (dy_counter < 31) begin
                            chary <= chary - 1;
                        end		
                        else begin
                            charstate_Next <= state_FALLING;
                            dy_counter <= 0;
                        end	
                    end
                    ///////////////////////////////////
                    state_FALLING: begin 
                        if(grounded_r == 1) begin
                            charstate_Next <= state_LEVEL;
                            dy_counter <= 0;
                        end 
                        else begin			
                            dy_counter	<= dy_counter + 1;	
                            
                            if ((foot_y + fall_increment) >= ground_r) begin   
                                                
                                chary <= ground_r - 60;                                     
                            
                                charstate_Next <= state_LEVEL;  
                                dy_counter <= 0;
                            end   
                            else begin
                                chary <= chary + fall_increment;                // otherwise, continue falling
                            end    
                        end
                    end 
                    ///////////////////////////////////
                    default : begin           
                        charstate_Next <= state_LEVEL;
                    end            
                endcase      
            end 
        end 
    end
    charstate_Curr <= charstate_Next;
end

//////////////////////////////////////////////////////////////////////
// determine the highest point under the player foot 
// to assign the 'ground' height
//////////////////////////////////////////////////////////////////////
localparam GROUNDING_IDLE   = 2'b00,
           GROUNDING_CHECK  = 2'b01,
           GROUNDING_SET    = 2'b10;
reg [1:0] grounding_state_r = GROUNDING_IDLE;
           
always @ (posedge clk_i) begin 
    if(rst_i) begin 
        grounding_state_r   <= GROUNDING_IDLE;
        ground_r            <= MAX_Y_CNT;
        tmp_ground          <= MAX_Y_CNT;
        grounded_r          <= FALSE;
    end 
    else begin 
        ///////////////////////////////////
        case (grounding_state_r)        
            GROUNDING_IDLE : begin 
                grounding_state_r <= ((pix_y == foot_y) && (pix_x == foot_x_start_w - 1)) ? GROUNDING_CHECK : GROUNDING_IDLE;  
            end
            ///////////////////////////////////            
            GROUNDING_CHECK : begin 
                if (foot_y <= LEVEL3) begin
                    tmp_ground <=   (surfaceActive_i[3] == 1) ? LEVEL3 :
                                    (surfaceActive_i[2] == 1) ? LEVEL2 :
                                    (surfaceActive_i[1] == 1) ? LEVEL1 :
                                    (surfaceActive_i[0] == 1) ? LEVEL0 :
                                    MAX_Y_CNT + PLAYER_H;
                end
                else if (foot_y <= LEVEL2) begin   
                    tmp_ground <=   (surfaceActive_i[2] == 1) ? LEVEL2 :
                                    (surfaceActive_i[1] == 1) ? LEVEL1 :
                                    (surfaceActive_i[0] == 1) ? LEVEL0 :
                                    MAX_Y_CNT + PLAYER_H; 
                end
                else if (foot_y <= LEVEL1) begin   
                    tmp_ground <=   (surfaceActive_i[1] == 1) ? LEVEL1 :
                                    (surfaceActive_i[0] == 1) ? LEVEL0 :
                                    MAX_Y_CNT + PLAYER_H; 
                end
                else if (foot_y <= LEVEL0) begin   
                    tmp_ground <=   (surfaceActive_i[0] == 1) ? LEVEL0 :
                                    MAX_Y_CNT + PLAYER_H;                 
                end
                else begin 
                    tmp_ground <=   MAX_Y_CNT + PLAYER_H;                 
                end
                //----//
                // get highest ground point underneath the player foot 
                if (pix_x == foot_x_start_w) begin 
                    ground_r <= tmp_ground;
                end
                else if (tmp_ground < ground_r) begin 
                    ground_r <= tmp_ground;
                end
                else 
                    ground_r <= ground_r; 
                //----//
                grounding_state_r <= (pix_x == foot_x_stop_w) ? GROUNDING_SET : GROUNDING_CHECK;            
            end 
            ///////////////////////////////////
            GROUNDING_SET : begin
                tmp_ground          <=   ground_r; 
                grounding_state_r   <= GROUNDING_IDLE;
                grounded_r          <= (foot_y == ground_r) ? TRUE : FALSE;            
            end 
            default : begin 
                grounding_state_r <= GROUNDING_IDLE;
                grounded_r <= FALSE;
            end 
        endcase     
    end             
end              
//////////////////////////////////////////////////////////////////////
// animate horizontal movements
always @ (posedge clk_i) begin 
    if(rst_i) begin
        walk_counter <= 0;
        walking <= 0;
    end 
    else begin 
        if(fwd_i || rvs_i) begin
            walking <= 1;
            if(frameRefresh_i) begin
                walk_counter <= walk_counter + 1'b1;
            end
        end    
        else begin
            walk_counter <= 0;
            walking <= 0;
        end    
    end        
end
//////////////////////////////////////////////////////////////////////
// animate muzzle flash
always @ (posedge clk_i) begin
    if(rst_i) begin 
        weapon_st_r       <= WEAPON_IDLE;
        weapon_st_prev_r  <= WEAPON_IDLE;
        flash_seq_timer_r <= 0;
    end 
    else begin 
        weapon_st_prev_r <= weapon_st_r;                            // store prev state
        case(weapon_st_r)       
            WEAPON_IDLE : begin     
                flash_seq_timer_r <= 0;                             // clear the sequence timer
                if (fire_i)                                         // if fire btn pressed, go to WEAPON_FIRING
                    weapon_st_r <= WEAPON_FIRING;
                else
                    weapon_st_r <= WEAPON_IDLE;   
            end 
            // FIRING ANIMATION
            WEAPON_FIRING : begin 
                //flash_color_r <= flash_color + flash_color_r;
                if(frameRefresh_i) begin                            // update registers at frame refresh
                    flash_seq_timer_r <= flash_seq_timer_r + 1;     // increment sequence timer 
                    if(&flash_seq_timer_r)                          // proceed to next state when timer at max value
                        weapon_st_r <= WEAPON_RECOIL;     
                    else 
                        weapon_st_r <= WEAPON_FIRING;                    
                end 
            end
            // RECOIL ANIMATION 
            WEAPON_RECOIL : begin 
                if(frameRefresh_i) begin                            // update registers at frame refresh
                    flash_seq_timer_r <= flash_seq_timer_r + 1;     // increment sequence timer 
                    if(flash_seq_timer_r[1]) begin                  // proceed to next state when bit 1 of timer is set (shorter duration than firing animation)
                        flash_seq_timer_r <= 0;
                        weapon_st_r <= WEAPON_IDLE;   
                    end 
                    else 
                        weapon_st_r <= WEAPON_RECOIL;                    
                end             
            end 
            default : begin 
                weapon_st_r       <= WEAPON_IDLE;
                flash_seq_timer_r <= 0;  
            end 
        endcase 
    end 
end     
flash_rom FLASH_ROM_1 (.clk_i(clk_i), .addr(flash_addr_w), .color_o(flash_color));         
//////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////
assign fall_increment = (charstate_Curr == state_FALLING) && (dy_counter == 32)? 0 :
                        (charstate_Curr == state_FALLING) && (dy_counter <  8) ? 1 :
                        (charstate_Curr == state_FALLING) && (dy_counter < 18) ? 2 :
                        (charstate_Curr == state_FALLING) && (dy_counter < 26) ? 4 :
                        (charstate_Curr == state_FALLING) && (dy_counter < 31) ? 6 :
                                                                                 8;
///////////////////////////////////
// PLAYER BODY COORDINATES
///////////////////////////////////
assign charx_w      = (player_dir == DIR_RVS) ? charx - 25 : CHAR_X_START;  // keep torso in same position when reversed
assign char_col 	= 	pix_x - charx_w; 
                                                     
assign char_row 	= pix_y - chary + char_offset;
 
assign char_body_w  = char_disp && (char_col <= PLAYER_FRONT_OFFSET);       // main parts of character head/torso
assign char_body    = char_body_w;

assign char_offset = weapon_st_r == WEAPON_FIRING ? 0 :
                     weapon_st_r == WEAPON_RECOIL ? CHAR_H :
                     grounded_r                   ? 0 : CHAR_H;

assign char_active 	= ((pix_x >= charx_w) && (pix_x < (charx_w + WIDTH)) &&
                       (pix_y >= chary) && (pix_y < (chary + CHAR_H)));
assign char_disp 	= char_active && (char_color != GRN); 

assign char_addr = (player_dir == DIR_RVS) ? {char_row, ~char_col} :
                                             {char_row, char_col};

///////////////////////////////////
// PLAYER LEG COORDINATES
///////////////////////////////////
assign legx = (player_dir == DIR_RVS) ? charx_w + LEG_DX + LEG_RVS : 
                             charx_w + LEG_DX;
assign legy = chary + 39;
					   
assign leg_col 		= pix_x - legx;
assign leg_row 		= pix_y - legy + leg_offset;

assign leg_offset = !grounded_r                         ? 72 : // char in air
                    (walking && (walk_counter < 8))     ? 24 : // step right 
                    (walking && (walk_counter > 15) &&
                                (walk_counter < 24))    ? 48 : // step left
                                                            0;

assign leg_active 	= ((pix_x >= legx) && (pix_x < (legx + LEG_W)) && // LEG_W +1
                       (pix_y >= legy) && (pix_y < (legy + LEG_H)));
assign leg_disp 	= leg_active && (leg_color != GRN); 

assign leg_addr  = (player_dir == DIR_RVS) ? {leg_row, ~leg_col} :
                                             {leg_row, leg_col};
                         
///////////////////////////////////
// PLAYER FEET COORDINATES
///////////////////////////////////
assign foot_x_b =  (player_dir == DIR_RVS) ? legx + 26  : legx + 6;
assign foot_x_f =  (player_dir == DIR_RVS) ? legx + 8   : legx + 24;

assign foot_y   =  legy + 21;	

assign foot_x_start_w = (player_dir == DIR_RVS) ?  foot_x_f : foot_x_b;
assign foot_x_stop_w =  (player_dir == DIR_RVS) ?  foot_x_b : foot_x_f; 

///////////////////////////////////
// MUZZLE FLASH ANIMATION 
assign flash_x_w = (player_dir == DIR_RVS) ? (charx_w - 7) : (charx_w + FLASH_X_OFFSET);
assign flash_y_w = chary + FLASH_Y_OFFSET;

assign flash_col_w = pix_x - flash_x_w;
assign flash_row_w = pix_y - flash_y_w;

assign flash_active_w = (weapon_st_r == WEAPON_FIRING) &&
                        ((pix_x >= flash_x_w) && (pix_x < (flash_x_w + 16)) &&
                         (pix_y >= flash_y_w) && (pix_y < (flash_y_w + 16))) &&
                         (flash_color != GRN);
                         
assign flash_addr_w = (player_dir == DIR_RVS) ? {flash_row_w, ~flash_col_w} :
                                                {flash_row_w, flash_col_w};
                                                
// set the fire_o enable signal when changing from firing to recoil animation - this activates the next projectile
assign fire_o = (weapon_st_r == WEAPON_RECOIL) && (weapon_st_prev_r == WEAPON_FIRING) ? 1 : 0;  
///////////////////////////////////
assign character_active_o = char_disp || leg_disp || flash_active_w;

assign player_x_o   = charx_w;
assign player_y_o   = chary;
assign player_dir_o = player_dir;

assign leg_color_w  = leg_color  | damage_color_r;  // combine player color with damage color 
assign char_color_w = char_color | damage_color_r;  // combine player color with damage color 
	
assign color_o 		= flash_active_w ? flash_color :// muzzle flash of weapon
                      char_disp     ? char_color_w ://
				      leg_disp      ? leg_color_w  :// char body/leg colors 
                                      GRN;                             
	
assign damage_display_o = damage_display_r; 

endmodule
