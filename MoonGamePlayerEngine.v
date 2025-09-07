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
    input disp_active, scrn_refresh, jump, fwd, rvs, 
    input [3:0]surfaceActive_i,
    input [10:0] pix_x, pix_y, 
    //input [(MAPMEM_BITS*(DISPLAY_COLS+1))-1:0] mapDataRAM_i,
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
wire[11:0] char_color; 

///////////////////////////////////
wire[9:0] legx;
wire[9:0] legy;

wire[4:0] leg_col;
wire[6:0] leg_row;
wire[7:0] leg_offset;

wire[11:0] leg_addr;
wire [11:0] leg_color;

wire [10:0] foot_x_b, foot_x_f,
            foot_x_start_w, foot_x_stop_w;
assign foot_x_start_w = (rvs) ?  foot_x_f : foot_x_b;
assign foot_x_stop_w =  (rvs) ?  foot_x_b : foot_x_f;         
///////////////////////////////////
reg[2:0] charstate_Curr, charstate_Next;


///////////////////////////////////
///////////////////////////////////
/*
wire [MAPMEM_BITS-1:0] mapDataRAM_w[0:DISPLAY_COLS];
// parse out the contents of the ram
assign mapDataRAM_w[0] = mapDataRAM_i[(MAPMEM_BITS-1)   :0];               
assign mapDataRAM_w[1] = mapDataRAM_i[(MAPMEM_BITS*2)-1 :MAPMEM_BITS];     
assign mapDataRAM_w[2] = mapDataRAM_i[(MAPMEM_BITS*3)-1 :MAPMEM_BITS*2];   
assign mapDataRAM_w[3] = mapDataRAM_i[(MAPMEM_BITS*4)-1 :MAPMEM_BITS*3];   
assign mapDataRAM_w[4] = mapDataRAM_i[(MAPMEM_BITS*5)-1 :MAPMEM_BITS*4];   
assign mapDataRAM_w[5] = mapDataRAM_i[(MAPMEM_BITS*6)-1 :MAPMEM_BITS*5];   
assign mapDataRAM_w[6] = mapDataRAM_i[(MAPMEM_BITS*7)-1 :MAPMEM_BITS*6];   
assign mapDataRAM_w[7] = mapDataRAM_i[(MAPMEM_BITS*8)-1 :MAPMEM_BITS*7];   
assign mapDataRAM_w[8] = mapDataRAM_i[(MAPMEM_BITS*9)-1 :MAPMEM_BITS*8];   
assign mapDataRAM_w[9] = mapDataRAM_i[(MAPMEM_BITS*10)-1:MAPMEM_BITS*9];   
assign mapDataRAM_w[10] = mapDataRAM_i[(MAPMEM_BITS*11)-1:MAPMEM_BITS*10];
*/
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
		if(scrn_refresh == 1) begin
            case(charstate_Curr) 
                state_LEVEL : begin      
                    //chary <= CHAR_Y_START;	
                    if (grounded_r == FALSE) begin
                        charstate_Next <= state_FALLING;
                    end
                    else if(grounded_r && jump) begin
                        charstate_Next <= state_JUMPING;
                    end

                    else
                        charstate_Next <= state_LEVEL;				
                end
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
    
                default : begin           
                    charstate_Next <= state_LEVEL;
                end            
            endcase      
        end      
    end
    charstate_Curr <= charstate_Next;
end

//////////////////////////////////////////////////////////////////////
// determine the highest point under the player foot 
// to assign the 'ground' height
//////////////////////////////////////////////////////////////////////
always @ (posedge clk_i) begin 
    if(rst_i) begin 
        ground_r <= MAX_Y_CNT;
        tmp_ground <= MAX_Y_CNT;
        grounded_r <= FALSE;
    end 
    else begin 
        ///////////////////////////////////
        if ((pix_y == foot_y) && (pix_x >= foot_x_start_w) && (pix_x < foot_x_stop_w)) begin
            ///////////////////////////////////
            if (foot_y <= LEVEL3) begin
                tmp_ground <=   (surfaceActive_i[3] == 1) ? LEVEL3 :
                                (surfaceActive_i[2] == 1) ? LEVEL2 :
                                (surfaceActive_i[1] == 1) ? LEVEL1 :
                                (surfaceActive_i[0] == 1) ? LEVEL0 :
                                MAX_Y_CNT;
            end
            else if (foot_y <= LEVEL2) begin   
                tmp_ground <=   (surfaceActive_i[2] == 1) ? LEVEL2 :
                                (surfaceActive_i[1] == 1) ? LEVEL1 :
                                (surfaceActive_i[0] == 1) ? LEVEL0 :
                                MAX_Y_CNT; 
            end
            else if (foot_y <= LEVEL1) begin   
                tmp_ground <=   (surfaceActive_i[1] == 1) ? LEVEL1 :
                                (surfaceActive_i[0] == 1) ? LEVEL0 :
                                MAX_Y_CNT; 
            end
            else if (foot_y <= LEVEL0) begin   
                tmp_ground <=   (surfaceActive_i[0] == 1) ? LEVEL0 :
                                MAX_Y_CNT;                 
            end
            else
                tmp_ground <=   MAX_Y_CNT;                 
            end
            ///////////////////////////////////
            if (pix_x == foot_x_b) begin 
                ground_r <= tmp_ground;
            end
            else if (tmp_ground <= ground_r) begin 
                ground_r <= tmp_ground;
            end
            else 
                ground_r <= ground_r; 
            ///////////////////////////////////            
        end
        ///////////////////////////////////
        if(scrn_refresh == 1) begin 
            grounded_r <= (foot_y == ground_r) ? 1 : 0;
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
        if(fwd || rvs) begin
            walking <= 1;
            if(scrn_refresh) begin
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
//////////////////////////////////////////////////////////////////////
assign fall_increment = (charstate_Curr == state_FALLING) && (dy_counter == 32)? 0 :
                        (charstate_Curr == state_FALLING) && (dy_counter <  8) ? 1 :
                        (charstate_Curr == state_FALLING) && (dy_counter < 18) ? 2 :
                        (charstate_Curr == state_FALLING) && (dy_counter < 26) ? 4 ://3 :
                        (charstate_Curr == state_FALLING) && (dy_counter < 31) ? 6 : //4 : 
                                                                                 8;//6;
///////////////////////////////////
// PLAYER BODY COORDINATES
///////////////////////////////////
assign charx_w = (rvs) ? charx - 25 : CHAR_X_START;  // keep torso in same position when reversed
assign char_col 	= 	pix_x - charx_w; //(char_active && rvs) ? body_dir - (pix_x - charx) :
                                                     
assign char_row 	= pix_y - chary + char_offset;
 
assign char_body_w  = char_disp && (char_col <= PLAYER_FRONT_OFFSET);       // main parts of character head/torso
assign char_body    = char_body_w;
//assign jump_pulse 	= jump & ~jump_prev;

assign char_offset = !grounded_r ? CHAR_H : 0;
assign char_active 	= ((pix_x >= charx_w) && (pix_x < (charx_w + WIDTH)) &&
                       (pix_y >= chary) && (pix_y < (chary + CHAR_H)));
assign char_disp 	= char_active && (char_color != GRN); 

assign char_addr = rvs ? {char_row, ~char_col} :
                         {char_row, char_col};

///////////////////////////////////
// PLAYER LEG COORDINATES
///////////////////////////////////
assign legx = (rvs) ? charx_w + LEG_DX + LEG_RVS : 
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

assign leg_addr  = rvs ? {leg_row, ~leg_col} :
                         {leg_row, leg_col};
                         
///////////////////////////////////
// PLAYER FEET COORDINATES
///////////////////////////////////
assign foot_x_b =  rvs ? legx + 26  : legx + 6;
assign foot_x_f =  rvs ? legx + 8   : legx + 24;

assign foot_y   =  legy + 21;	
///////////////////////////////////
///////////////////////////////////
assign character_active_o = char_disp || leg_disp;

assign player_x_o = charx_w;
assign player_y_o = chary;
	
assign color_o 		= char_disp  ? char_color :
				      leg_disp   ? leg_color  :
				      GRN;
	
endmodule
