`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/24/2023 06:13:21 PM
// Design Name: 
// Module Name: character_controller
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: This module determines if the player has collided with any map objects - 
//              edges, hills, corners. These are 'barrier' type objects.
//
//              The logic is defined such that if the player encounters a barrier object,
//              a collision will register if none of the objects below the barrier object 
//              are surfaces AND the player is grounded. This allows the player to jump past
//              barrier objects on levels above, but still encounter them as barriers when walking 
//              on a surface. 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module MoonGameCollisionDetection #(                                   
                                    `include "MoonGameMapParams.v"
                                    ,
                                    `include "MoonGameParams.v"
                                    )
    (
    input clk_i, rst_i, fwd_i, rvs_i, player_active_i, screenRefresh_i, grounded_i,
    input [10:0] px_i, py_i,
    input[9:0] player_x_i, player_y_i,
    input[3:0]currColDisplay_i,
	input [(MAPMEM_BITS*(DISPLAY_COLS+1))-1:0] mapDataRAM_i,     
    output reg[3:0] barrier_object_r, player_col_r,
    output[7:0] next_obj,
	output collision_right_o, collision_left_o 
    );    

reg [3:0] //player_col_r = 0, // active column where the player sprite is
          col_left_r = 0,   // column to left of player sprite 
          col_right_r = 0;  // column to right of player sprite
reg [3:0] surface_object_r = 0;//, 
          //barrier_object_r = 0;
reg collision_left_r = FALSE, 
    collision_right_r = FALSE;
// objects in ram to either side and down of player 
//
//        col     col    col   
//       _ _ _ _ _ _ _ _ _ _ _    
//      | left |       |right |
//      |      | player|      |     row
//      |______|_ _ _ _|______|
//      | left |\/\/\/\|right |
//      | dn   |/\/\/\/| dn   |     row 
//      |______|\/\/\/\|______|
//      
reg [OBJECT_BITS-1:0]   object_right_r, 
                        object_right_dn_r, 
                        object_left_r, 
                        object_left_dn_r;

wire [9:0]player_y_foot_w;
assign player_y_foot_w = player_y_i + 60;
///////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////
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
//////////////////////////////////////////////////////////////////////////////////
///////////////////////////////////
// check columns to left and right of player for surfaces 

// TRUE IF ANY OBJECTS BELOW AND TO LEFT/RIGHT OF PLAYER ARE SURFACES 
reg surfacesActiveLeft_r,
    surfacesActiveRight_r;

// 1 BIT PER LEVEL TO FLAG IF A SURFACE 
wire [3:0] surfacesActiveLeft_w, 
           surfacesActiveRight_w;

assign surfacesActiveLeft_w[3] = (mapDataRAM_w[col_left_r][31:24] == FILL_O) ? 0 : |((mapDataRAM_w[col_left_r][31:24] & SURFACE_ACT));
assign surfacesActiveLeft_w[2] = (mapDataRAM_w[col_left_r][23:16] == FILL_O) ? 0 : |((mapDataRAM_w[col_left_r][23:16] & SURFACE_ACT));
assign surfacesActiveLeft_w[1] = (mapDataRAM_w[col_left_r][15:8]  == FILL_O) ? 0 : |((mapDataRAM_w[col_left_r][15:8]  & SURFACE_ACT));
assign surfacesActiveLeft_w[0] = (mapDataRAM_w[col_left_r][7:0]   == FILL_O) ? 0 : |((mapDataRAM_w[col_left_r][7:0]   & SURFACE_ACT));

assign surfacesActiveRight_w[3] = (mapDataRAM_w[col_right_r][31:24] == FILL_O) ? 0 : |((mapDataRAM_w[col_right_r][31:24] & SURFACE_ACT));
assign surfacesActiveRight_w[2] = (mapDataRAM_w[col_right_r][23:16] == FILL_O) ? 0 : |((mapDataRAM_w[col_right_r][23:16] & SURFACE_ACT));
assign surfacesActiveRight_w[1] = (mapDataRAM_w[col_right_r][15:8]  == FILL_O) ? 0 : |((mapDataRAM_w[col_right_r][15:8]  & SURFACE_ACT));
assign surfacesActiveRight_w[0] = (mapDataRAM_w[col_right_r][7:0]   == FILL_O) ? 0 : |((mapDataRAM_w[col_right_r][7:0]   & SURFACE_ACT));

// CHECK IF OBJECTS TO LEFT AND RIGHT ARE BARRIER-TYPE OBJECTS 
reg barrier_o_right_r,         
    barrier_o_left_r;

reg [1:0]o_right_r,
         o_left_r;

wire [3:0]  barrier_left_w, 
            barrier_right_w;
     
assign barrier_left_w[3]  = (mapDataRAM_w[col_left_r][31:24]  == RIGHT_CORNER_O) || 
                            (mapDataRAM_w[col_left_r][31:24]  == RIGHT_EDGE_O)   ||
                            (mapDataRAM_w[col_left_r][31:24]  == HILL_O);    
assign barrier_left_w[2]  = (mapDataRAM_w[col_left_r][23:16]  == RIGHT_CORNER_O) ||
                            (mapDataRAM_w[col_left_r][23:16]  == RIGHT_EDGE_O)   ||
                            (mapDataRAM_w[col_left_r][23:16]  == HILL_O);
assign barrier_left_w[1]  = (mapDataRAM_w[col_left_r][15:8]   == RIGHT_CORNER_O) ||
                            (mapDataRAM_w[col_left_r][15:8]   == RIGHT_EDGE_O)   ||
                            (mapDataRAM_w[col_left_r][15:8]   == HILL_O);
assign barrier_left_w[0]  = (mapDataRAM_w[col_left_r][7:0]    == RIGHT_CORNER_O) ||
                            (mapDataRAM_w[col_left_r][7:0]    == RIGHT_EDGE_O)   ||
                            (mapDataRAM_w[col_left_r][7:0]    == HILL_O);

assign barrier_right_w[3] = (mapDataRAM_w[col_right_r][31:24] == LEFT_CORNER_O)  || 
                            (mapDataRAM_w[col_right_r][31:24] == LEFT_EDGE_O)    ||
                            (mapDataRAM_w[col_right_r][31:24] == HILL_O);        
assign barrier_right_w[2] = (mapDataRAM_w[col_right_r][23:16] == LEFT_CORNER_O)  ||
                            (mapDataRAM_w[col_right_r][23:16] == LEFT_EDGE_O)    ||
                            (mapDataRAM_w[col_right_r][23:16] == HILL_O);        
assign barrier_right_w[1] = (mapDataRAM_w[col_right_r][15:8]  == LEFT_CORNER_O)  ||
                            (mapDataRAM_w[col_right_r][15:8]  == LEFT_EDGE_O)    ||
                            (mapDataRAM_w[col_right_r][15:8]  == HILL_O);        
assign barrier_right_w[0] = (mapDataRAM_w[col_right_r][7:0]   == LEFT_CORNER_O)  ||
                            (mapDataRAM_w[col_right_r][7:0]   == LEFT_EDGE_O)    ||
                            (mapDataRAM_w[col_right_r][7:0]   == HILL_O);
   

// LATCH THE CURRENT COLUMN 

always @ (posedge clk_i) begin
    if(rst_i) begin
        player_col_r            <= 0;
        col_left_r              <= 0;
        col_right_r             <= 0;
        object_right_r          <= EMPTY_O; 
        object_right_dn_r       <= EMPTY_O; 
        object_left_r           <= EMPTY_O; 
        object_left_dn_r        <= EMPTY_O; 
        
        o_right_r               <= 0;
        o_left_r                <= 0;
        
        surfacesActiveRight_r   <= 0;
        surfacesActiveLeft_r    <= 0;
    end
    else begin
            // DEBUG
        barrier_object_r[1] <= barrier_o_left_r;             
        barrier_object_r[0] <= barrier_o_right_r;     
        // get columns during first last row of display
        if (((rvs_i && (px_i == player_x_i + 58)) ||
            (px_i == player_x_i + 6)) && (py_i == 0)) begin
            player_col_r            <= currColDisplay_i;
            col_left_r              <= currColDisplay_i - 1;
            col_right_r             <= currColDisplay_i + 1;            
        end

        if (player_y_foot_w <= LEVEL3) begin
            o_right_r[RMEM]         <= FALSE;  
            o_right_r[RDMEM]        <= FALSE; 
            o_left_r[LMEM]          <= FALSE;  
            o_left_r[LDMEM]         <= FALSE;
    
            surfacesActiveRight_r   <= |surfacesActiveRight_w;
            surfacesActiveLeft_r    <= |surfacesActiveLeft_w;
    
        end
        else if (player_y_foot_w <= LEVEL2) begin
            o_right_r[RMEM]         <= barrier_right_w[3];  
            o_right_r[RDMEM]        <= surfacesActiveRight_w[2];  
            o_left_r[LMEM]          <= barrier_left_w[3];  
            o_left_r[LDMEM]         <= surfacesActiveLeft_w[2];  

            surfacesActiveRight_r   <= surfacesActiveRight_w[2] | 
                                       surfacesActiveRight_w[1] |
                                       surfacesActiveRight_w[0];
            surfacesActiveLeft_r    <= surfacesActiveLeft_w[2] | 
                                       surfacesActiveLeft_w[1] |
                                       surfacesActiveLeft_w[0];
     
        end
        else if (player_y_foot_w <= LEVEL1) begin
            o_right_r[RMEM]         <= barrier_right_w[2];  
            o_right_r[RDMEM]        <= surfacesActiveRight_w[1];  
            o_left_r[LMEM]          <= barrier_left_w[2];  
            o_left_r[LDMEM]         <= surfacesActiveLeft_w[1];
            
            surfacesActiveRight_r   <= surfacesActiveRight_w[1] |
                                       surfacesActiveRight_w[0];
            surfacesActiveLeft_r    <= surfacesActiveLeft_w[1] |
                                       surfacesActiveLeft_w[0];            
          
        end
        
        else if (player_y_foot_w <= LEVEL0) begin
            o_right_r[RMEM]         <= barrier_right_w[1];  
            o_right_r[RDMEM]        <= surfacesActiveRight_w[0];  
            o_left_r[LMEM]          <= barrier_left_w[1];  
            o_left_r[LDMEM]         <= surfacesActiveLeft_w[0];   
            
            surfacesActiveRight_r   <= surfacesActiveRight_w[0];
            surfacesActiveLeft_r    <= surfacesActiveLeft_w[0];            
            
        end         
        else begin
            o_right_r[RMEM]         <= barrier_right_w[0];  
            o_right_r[RDMEM]        <= FALSE;
            o_left_r[LMEM]          <= barrier_left_w[0];  
            o_left_r[LDMEM]         <= FALSE;
            
            surfacesActiveRight_r   <= FALSE;
            surfacesActiveLeft_r    <= FALSE;             
            
        end   
        /*
        if (player_y_foot_w <= LEVEL3) begin
            object_right_r      <= EMPTY_O;  
            object_right_dn_r   <= mapDataRAM_w[col_right_r][L3_MEM:L3_MEM-(OBJECT_BITS-1)]; 
            object_left_r       <= EMPTY_O;
            object_left_dn_r    <= mapDataRAM_w[col_left_r][L3_MEM:L3_MEM-(OBJECT_BITS-1)];
    
        end
        else if (player_y_foot_w <= LEVEL2) begin
            object_right_r      <= mapDataRAM_w[col_right_r][L3_MEM:L3_MEM-(OBJECT_BITS-1)];  
            object_right_dn_r   <= mapDataRAM_w[col_right_r][L2_MEM:L2_MEM-(OBJECT_BITS-1)]; 
            object_left_r       <= mapDataRAM_w[col_left_r][L3_MEM:L3_MEM-(OBJECT_BITS-1)];
            object_left_dn_r    <= mapDataRAM_w[col_left_r][L2_MEM:L2_MEM-(OBJECT_BITS-1)];            
    
    
        end
        else if (player_y_foot_w <= LEVEL1) begin
            object_right_r      <= mapDataRAM_w[col_right_r][L2_MEM:L2_MEM-(OBJECT_BITS-1)];  
            object_right_dn_r   <= mapDataRAM_w[col_right_r][L1_MEM:L1_MEM-(OBJECT_BITS-1)]; 
            object_left_r       <= mapDataRAM_w[col_left_r][L2_MEM:L2_MEM-(OBJECT_BITS-1)];
            object_left_dn_r    <= mapDataRAM_w[col_left_r][L1_MEM:L1_MEM-(OBJECT_BITS-1)];
        end
        
        else if (player_y_foot_w <= LEVEL0) begin
            object_right_r      <= mapDataRAM_w[col_right_r][L1_MEM:L1_MEM-(OBJECT_BITS-1)];  
            object_right_dn_r   <= mapDataRAM_w[col_right_r][L0_MEM:L0_MEM-(OBJECT_BITS-1)]; 
            object_left_r       <= mapDataRAM_w[col_left_r][L1_MEM:L1_MEM-(OBJECT_BITS-1)];
            object_left_dn_r    <= mapDataRAM_w[col_left_r][L0_MEM:L0_MEM-(OBJECT_BITS-1)];   
        end        
        else begin
            object_right_r      <= mapDataRAM_w[col_right_r][L0_MEM:L0_MEM-(OBJECT_BITS-1)];  
            object_right_dn_r   <= LEFT_EDGE_O;
            object_left_r       <= mapDataRAM_w[col_left_r][L0_MEM:L0_MEM-(OBJECT_BITS-1)];
            object_left_dn_r    <= RIGHT_EDGE_O;        
        end   
        */        
        //end
    end    
end

assign next_obj = object_right_r;
//////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////
// DETERMINE IF OBJECTS ARE CONSIDERED SURFACES OR BARRIERS
// BARRIERS ARE FOR HORIZONTAL COLLISIONS 

always @(*) begin 

    case(o_right_r[RMEM])
        TRUE : begin 
            // OBJECT TO RIGHT IS BARRIER-TYPE, NO OBJECTS BELOW ARE SURFACES 
            if (surfacesActiveRight_r == FALSE)
                barrier_o_right_r = TRUE;
            // OBJECT TO RIGHT IS BARRIER-TYPE, OBJECT BELOW NOT SURFACE, PLAYER GROUNDED     
            else if (grounded_i && (o_right_r[RDMEM] == FALSE))
                barrier_o_right_r = TRUE;
            else 
                barrier_o_right_r = FALSE;
        end 
        FALSE : begin 
            barrier_o_right_r = FALSE;        
        end 
           
        default : begin 
            barrier_o_right_r = FALSE;
        end 
    endcase  

    case(o_left_r[LMEM])
        TRUE : begin 
            // OBJECT TO LEFT IS BARRIER-TYPE, NO OBJECTS BELOW ARE SURFACES 
            if (surfacesActiveLeft_r == FALSE)
                barrier_o_left_r = TRUE;
            // OBJECT TO LEFT IS BARRIER-TYPE, OBJECT BELOW NOT SURFACE, PLAYER GROUNDED     
            else if (grounded_i && (o_left_r[LDMEM] == FALSE))
                barrier_o_left_r = TRUE;
            else 
                barrier_o_left_r = FALSE;
        end 
        FALSE : begin 
            barrier_o_left_r = FALSE;        
        end 
           
        default : begin 
            barrier_o_left_r = FALSE;
        end 
    endcase
    
        
end         
/*
always @(*) begin
    ///////////////////////////////////
    // OBJECT TO RIGHT AND DOWN OF PLAYER 
    ///////////////////////////////////   
    case(object_right_dn_r) 
        FLAT_O : begin
            surface_object_r[RT_DN_MEM] = TRUE; 
            barrier_object_r[RT_DN_MEM] = FALSE;
                 
        end
        
        LEFT_CORNER_O : begin
            surface_object_r[RT_DN_MEM] = TRUE; 
            barrier_object_r[RT_DN_MEM] = TRUE ;
         
        end     
         
        RIGHT_CORNER_O : begin
            surface_object_r[RT_DN_MEM] = TRUE; 
            barrier_object_r[RT_DN_MEM] = FALSE;

        end   
                 
        LEFT_EDGE_O : begin
            surface_object_r[RT_DN_MEM] = FALSE;
            barrier_object_r[RT_DN_MEM] = TRUE;
        end   
                 
        RIGHT_EDGE_O : begin
            surface_object_r[RT_DN_MEM] = FALSE;
            barrier_object_r[RT_DN_MEM] = FALSE;
        
        end
        
        HILL_O : begin
            surface_object_r[RT_DN_MEM] = TRUE;
            barrier_object_r[RT_DN_MEM] = TRUE;
                 
        end
        
        PLATFORM_O : begin
            surface_object_r[RT_DN_MEM] = TRUE;
            barrier_object_r[RT_DN_MEM] = FALSE ;
        end
        
        FILL_O : begin
            surface_object_r[RT_DN_MEM] = FALSE;
            barrier_object_r[RT_DN_MEM] = FALSE;
        end
        
        EMPTY_O : begin 
            surface_object_r[RT_DN_MEM] = FALSE;
            barrier_object_r[RT_DN_MEM] = FALSE;

        end    
        
        default : begin
            surface_object_r[RT_DN_MEM] = FALSE;
            barrier_object_r[RT_DN_MEM] = FALSE;     
        end     
    endcase
    
    ///////////////////////////////////
    // OBJECT TO RIGHT OF PLAYER 
    ///////////////////////////////////     
    case (object_right_r)  
        FLAT_O : begin
            surface_object_r[RT_MEM] = TRUE; 
            barrier_object_r[RT_MEM] = FALSE;
                 
        end
        
        LEFT_CORNER_O : begin
            surface_object_r[RT_MEM] = TRUE; 
            
            // corner only a barrier if object below is not a surface 
            if(surface_object_r[RT_DN_MEM] == TRUE)  
                barrier_object_r[RT_MEM] = FALSE;
            else 
                barrier_object_r[RT_MEM] = TRUE; 
        end     
         
        RIGHT_CORNER_O : begin
            surface_object_r[RT_MEM] = TRUE; 
            barrier_object_r[RT_MEM] = FALSE;

        end   
                 
        LEFT_EDGE_O : begin
            surface_object_r[RT_MEM] = FALSE;
            
            // edge only a barrier if object below is not a surface 
            if(surface_object_r[RT_DN_MEM] == TRUE)  
                barrier_object_r[RT_MEM] = FALSE;
            else 
                barrier_object_r[RT_MEM] = TRUE; 
        end   
                 
        RIGHT_EDGE_O : begin
            surface_object_r[RT_MEM] = FALSE;
            barrier_object_r[RT_MEM] = FALSE;
        
        end
        
        HILL_O : begin
            surface_object_r[RT_MEM] = TRUE;
            // hill only a barrier if object below is not a surface 
            if(surface_object_r[RT_DN_MEM] == TRUE)  
                barrier_object_r[RT_MEM] = FALSE;
            else 
                barrier_object_r[RT_MEM] = TRUE; 
                 
        end
        
        PLATFORM_O : begin
            surface_object_r[RT_MEM] = TRUE;
            barrier_object_r[RT_MEM] = FALSE ;
        end
        
        FILL_O : begin
            surface_object_r[RT_MEM] = FALSE;
            barrier_object_r[RT_MEM] = FALSE;
        end
        
        EMPTY_O : begin 
            surface_object_r[RT_MEM] = FALSE;
            barrier_object_r[RT_MEM] = FALSE;

        end    
        
        default : begin
            surface_object_r[RT_MEM] = FALSE;
            barrier_object_r[RT_MEM] = FALSE;      
        end
    endcase
    
    ///////////////////////////////////
    // OBJECT TO LEFT AND DOWN OF PLAYER 
    /////////////////////////////////// 
    case(object_left_dn_r) 
        FLAT_O : begin
            surface_object_r[LFT_DN_MEM] = TRUE; 
            barrier_object_r[LFT_DN_MEM] = FALSE;
                 
        end
        
        LEFT_CORNER_O : begin
            surface_object_r[LFT_DN_MEM] = TRUE; 
            barrier_object_r[LFT_DN_MEM] = FALSE ;
         
        end     
         
        RIGHT_CORNER_O : begin
            surface_object_r[LFT_DN_MEM] = TRUE; 
            barrier_object_r[LFT_DN_MEM] = TRUE;

        end   
                 
        LEFT_EDGE_O : begin
            surface_object_r[LFT_DN_MEM] = FALSE;
            barrier_object_r[LFT_DN_MEM] = FALSE;
        end   
                 
        RIGHT_EDGE_O : begin
            surface_object_r[LFT_DN_MEM] = FALSE;
            barrier_object_r[LFT_DN_MEM] = TRUE;
        
        end
        
        HILL_O : begin
            surface_object_r[LFT_DN_MEM] = TRUE;
            barrier_object_r[LFT_DN_MEM] = TRUE;
                 
        end
        
        PLATFORM_O : begin
            surface_object_r[LFT_DN_MEM] = TRUE;
            barrier_object_r[LFT_DN_MEM] = FALSE ;
        end
        
        FILL_O : begin
            surface_object_r[LFT_DN_MEM] = FALSE;
            barrier_object_r[LFT_DN_MEM] = FALSE;
        end
        
        EMPTY_O : begin 
            surface_object_r[LFT_DN_MEM] = FALSE;
            barrier_object_r[LFT_DN_MEM] = FALSE;

        end    
        
        default : begin
            surface_object_r[LFT_DN_MEM] = FALSE;
            barrier_object_r[LFT_DN_MEM] = FALSE;     
        end     
    endcase

    ///////////////////////////////////
    // OBJECT TO LEFT OF PLAYER 
    ///////////////////////////////////     
    case (object_left_r)  
        FLAT_O : begin
            surface_object_r[LFT_MEM] = TRUE; 
            barrier_object_r[LFT_MEM] = FALSE;
                 
        end
        
        LEFT_CORNER_O : begin
            surface_object_r[LFT_MEM] = TRUE; 
            barrier_object_r[LFT_MEM] = FALSE;
 
        end     
         
        RIGHT_CORNER_O : begin
            surface_object_r[LFT_MEM] = TRUE; 
            // corner only a barrier if object below is not a surface 
            if(surface_object_r[LFT_DN_MEM] == TRUE)  
                barrier_object_r[LFT_MEM] = FALSE;
            else 
                barrier_object_r[LFT_MEM] = TRUE;

        end   
                 
        LEFT_EDGE_O : begin
            surface_object_r[LFT_MEM] = FALSE;
            barrier_object_r[LFT_MEM] = FALSE;            
 
        end   
                 
        RIGHT_EDGE_O : begin
            surface_object_r[LFT_MEM] = FALSE;
            // edge only a barrier if object below is not a surface 
            if(surface_object_r[LFT_DN_MEM] == TRUE)  
                barrier_object_r[LFT_MEM] = FALSE;
            else 
                barrier_object_r[LFT_MEM] = TRUE;
        
        end
        
        HILL_O : begin
            surface_object_r[LFT_MEM] = TRUE;
            // hill only a barrier if object below is not a surface 
            if(surface_object_r[LFT_DN_MEM] == TRUE)  
                barrier_object_r[LFT_MEM] = FALSE;
            else 
                barrier_object_r[LFT_MEM] = TRUE; 
                 
        end
        
        PLATFORM_O : begin
            surface_object_r[LFT_MEM] = TRUE;
            barrier_object_r[LFT_MEM] = FALSE ;
        end
        
        FILL_O : begin
            surface_object_r[LFT_MEM] = FALSE;
            barrier_object_r[LFT_MEM] = FALSE;
        end
        
        EMPTY_O : begin 
            surface_object_r[LFT_MEM] = FALSE;
            barrier_object_r[LFT_MEM] = FALSE;

        end    
        
        default : begin
            surface_object_r[LFT_MEM] = FALSE;
            barrier_object_r[LFT_MEM] = FALSE;      
        end
    endcase               
end
*/

// SET COLLISION SIGNALS IF COLLISION DETECTED
// CLEAR COLLISION SIGNALS AT SCREEN REFRESH
always @ (posedge clk_i) begin
    if(rst_i) begin
        collision_left_r    <= FALSE;
        collision_right_r   <= FALSE;
        
    end
    else begin
        if ((px_i == player_x_i + PLAYER_FRONT_OFFSET) &&
           (player_active_i == TRUE) &&
           (currColDisplay_i == col_right_r) &&
           (barrier_o_right_r == TRUE)) begin
            collision_right_r <= TRUE;
        end 
        if ((px_i == player_x_i + PLAYER_FRONT_OFFSET) &&
           (player_active_i == TRUE) &&
           (currColDisplay_i == col_left_r) &&
           (barrier_o_left_r == TRUE)) begin
            collision_left_r <= TRUE;
        end      
            
        if(screenRefresh_i) begin 
            collision_right_r <= FALSE;
            collision_left_r  <= FALSE;
        end 

        
    end 
end 

assign collision_right_o = collision_right_r;
assign collision_left_o = collision_left_r;
	
endmodule
