`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/05/2024 03:16:22 PM
// Design Name: 
// Module Name: MoonGameController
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


module MoonGameController #(       
                            `include "MoonGameParams.v"
                            )
    (
    input clkMain_i, clk100MHz_i, rst_i, 
    input [10:0] px_i, py_i,    // x = cols, y = rows
    input fwd_i, rvs_i, jump_i, mid_i,
    input screenRefresh_i, disp_active_i,
    output bot_fire_o,
    output [11:0] color_o
    );
   

           
// GAME PARAMETERS           
localparam INIT_HEALTH = 2'b11;

// REGISTERS
//----------
// state/map registers/wires 
wire game_reset_w, game_level_transition_w, difficulty_sel_w;
reg player_reset_next_r, 
    game_level_transition_r,
    game_level_transition_next_r,
    difficulty_sel_r, difficulty_sel_next_r;
    
reg [2:0] map_select_r = 0, map_select_next_r;
wire[2:0] map_select_w;
reg [MG_STATEBITS-1:0] mgStateCurr_r = MG_INIT,
                       mgStateNext_r;



// WIRES
wire [MG_STATEBITS-1:0] mgState_w;
wire [PLAYER_MAX_DAMAGE-1:0] damage_w;
wire endOfMap_w;
wire [1:0] playerHealthCurr_w;
wire rvs_en_w, fwd_en_w;
reg[10:0] px_r, py_r;
reg moonROM_busy_r, moonROM_busy_prev_r;

wire moonROM_busy_w, moonROM_busy_done_w;
wire ready_next_w;

wire bot_fire_w;

reg fwd_p, rvs_p, jump_p, mid_p;
wire fwd_e_w, rvs_e_w, jump_e_w, mid_e_w;
assign fwd_e_w  =  fwd_i & ~fwd_p;
assign rvs_e_w  =  rvs_i & ~rvs_p;
assign jump_e_w = jump_i & ~jump_p;
assign mid_e_w  =  mid_i & ~mid_p;
assign moonROM_busy_done_w = ~moonROM_busy_r & moonROM_busy_prev_r;
//////////////////////////////////////////////////////////////////////////////////
// SUB-MODULES
//------------

// graphics engine
GraphicsController GCTLR (.clk_i(clkMain_i), .clk100MHz_i(clk100MHz_i), .rst_i (game_level_transition_w),//(game_reset_w), 
                          .px_i(px_r), .py_i(py_r),
                          .fwd_i(fwd_i), .rvs_i(rvs_i), .jump_i(jump_i), .mid_i(mid_i),
                          .screenRefresh_i(screenRefresh_i),
                          .disp_active_i(disp_active_i), 
                          .map_select_i(map_select_w), .difficulty_sel_i(difficulty_sel_w),
                          .moonROM_busy_o(moonROM_busy_w),
                          .damage_o(damage_w),
                          .bot_fire_o(bot_fire_w),
                          .endOfMap_o(endOfMap_w),
                          .ready_next_o(ready_next_w),
                          .gameState_i(mgState_w), .color_o(color_o));

// L/R controller

// collision controller

//////////////////////////////////////////////////////////////////////////////////
// GAME STATE MACHINE
//////////////////////////////////////////////////////////////////////////////////
// latch pixel counters in with 100 MHz clock 
always@(posedge clk100MHz_i) begin
    px_r <= px_i;
    py_r <= py_i;
end     
  
// synchronous next-state assignment
always@(posedge clk100MHz_i) begin
    if (game_reset_w) begin
        mgStateCurr_r           <= MG_INIT;
        fwd_p                   <= 1'bx;
        rvs_p                   <= 1'bx;
        jump_p                  <= 1'bx;
        mid_p                   <= 1'bx;
        map_select_r            <= 0;
        difficulty_sel_r        <= DIFF_EASY; 
        game_level_transition_r <= FALSE;
        moonROM_busy_r          <= 0;
        moonROM_busy_prev_r     <= 1'bx;
        
    end
    else begin
        fwd_p                   <= fwd_i;
        rvs_p                   <= rvs_i;
        jump_p                  <= jump_i;
        mid_p                   <= mid_i;
        map_select_r            <= map_select_next_r;
        difficulty_sel_r        <= difficulty_sel_next_r;
        mgStateCurr_r           <= mgStateNext_r;
        game_level_transition_r <= game_level_transition_next_r;
        moonROM_busy_r          <= moonROM_busy_w;
        moonROM_busy_prev_r     <= moonROM_busy_r;
    end
end       

//////////////////////////////////////////////////////////////////////////////////
// game state logic
always @(*) begin
    
    // maintain current gameplay registers by default
        mgStateNext_r                   = mgStateCurr_r; // WAS PREVIOUSLY COMMENTED OUT
        player_reset_next_r             = FALSE;
        game_level_transition_next_r    = FALSE; 
        map_select_next_r               = map_select_r;
        difficulty_sel_next_r           = difficulty_sel_r;
        // game logic
        case(mgStateCurr_r) 
            MG_INIT: begin
                mgStateNext_r           = MG_SPLASH_SCRN;
                map_select_next_r       = 0;
                difficulty_sel_next_r   = DIFF_EASY;
            end        
            MG_SPLASH_SCRN: begin
                // PRESS ANY BUTTON TO GO TO NEXT STATE 
                if((fwd_e_w || rvs_e_w || jump_e_w || mid_e_w) && (~moonROM_busy_w)) begin            
                    mgStateNext_r       = MG_MSG_SCRN;
                end
                else begin
                    mgStateNext_r       = MG_SPLASH_SCRN;
                end
                map_select_next_r       = 0;
            end 
            MG_MSG_SCRN :begin 
                // PRESS FIRE BUTTON TO PLAY GAME
                if (mid_e_w) begin //((fwd_e_w || rvs_e_w || jump_e_w || mid_e_w)) begin            
                    mgStateNext_r       = MG_LEVEL_TEXT;
                end
                else if (jump_e_w) begin
                    difficulty_sel_next_r = ~difficulty_sel_r;
                    mgStateNext_r       = MG_MSG_SCRN;    
                end
                else begin               
                    mgStateNext_r       = MG_MSG_SCRN;
                end    
                map_select_next_r       = 0;                
            end 
            MG_LEVEL_TEXT : begin 
                if(ready_next_w) begin   
                    if(map_select_r == 0) begin 
                        mgStateNext_r   = MG_PLAY_LEVEL;  
                                              
                    end                    
                    if(map_select_r == 1) begin 
                        mgStateNext_r   = MG_PLAY_LEVEL_2;  
                                              
                    end 
                    else if(map_select_r == 2) begin 
                        mgStateNext_r   = MG_PLAY_LEVEL_3; 
                    end
                end 
                    else 
                        mgStateNext_r = MG_LEVEL_TEXT;                   
            end
           
            MG_PLAY_LEVEL: begin
                map_select_next_r   = 0;
                if(damage_w == 0) begin 
                    mgStateNext_r       = MG_PLAYERLOST;
                    //map_select_next_r   = 0;
                end 
                else if (endOfMap_w) begin 
                    mgStateNext_r       = MG_LEVEL_TRANSITION;
                    //map_select_next_r   = 1;
                end 
                else begin 
                    mgStateNext_r       = MG_PLAY_LEVEL;
                    //map_select_next_r   = 0;
                end     
            end  
            MG_PLAY_LEVEL_2: begin
                map_select_next_r   = 1;
                if(damage_w == 0) begin 
                    mgStateNext_r       = MG_PLAYERLOST;
                    //map_select_next_r   = 0;
                end 
                else if (endOfMap_w) begin 
                    mgStateNext_r       = MG_LEVEL_TRANSITION;
                    //map_select_next_r   = 2;
                end 
                else begin 
                    mgStateNext_r       = MG_PLAY_LEVEL_2;
                    //map_select_next_r   = 1;
                end     
            end 
            
            MG_PLAY_LEVEL_3: begin
                map_select_next_r   = 2;
                if(damage_w == 0) begin 
                    mgStateNext_r       = MG_PLAYERLOST;
                    //map_select_next_r   = map_select_next_r;
                end 
                else if (endOfMap_w) begin 
                    mgStateNext_r       = MG_PLAYERWIN;
                    //map_select_next_r   = 2;
                end 
                else begin 
                    mgStateNext_r       = MG_PLAY_LEVEL_3;
                    //map_select_next_r   = 2;
                end     
            end 
            
            MG_LEVEL_TRANSITION: begin
                //mgStateNext_r           = MG_PLAY_LEVEL;
                
                if(ready_next_w && mid_e_w) begin                 
                    map_select_next_r               = map_select_r + 1;
                    game_level_transition_next_r    = TRUE;
                    mgStateNext_r                   = MG_LEVEL_LOADING; 
                end 
                else begin
                    mgStateNext_r                   = MG_LEVEL_TRANSITION; 
                    //map_select_next_r               = map_select_next_r;
                end 
            end 
            MG_LEVEL_LOADING : begin 
                if(moonROM_busy_done_w) begin           // wait for new bot RAM to load from the map  
                   mgStateNext_r = MG_LEVEL_TEXT;

                   //if(map_select_r == 0) begin 
                    //    mgStateNext_r   = MG_PLAY_LEVEL;  
                    //                          
                    //end                    
                    //if(map_select_r == 1) begin 
                    //    mgStateNext_r   = MG_PLAY_LEVEL_2;  
                    //                          
                    //end 
                    //else if(map_select_r == 2) begin 
                    //    mgStateNext_r   = MG_PLAY_LEVEL_3; 
                    //end 
                end              
                else begin 
                    mgStateNext_r       = MG_LEVEL_LOADING; 
                    map_select_next_r   = map_select_r;                
                end           
            end 
            MG_PLAYERWIN: begin
                if(ready_next_w && (fwd_e_w || rvs_e_w || jump_e_w || mid_e_w)) begin            
                    mgStateNext_r           = MG_INIT;
                    player_reset_next_r     = TRUE;
                    map_select_next_r       = map_select_r;
                end
                else begin
                    mgStateNext_r           = MG_PLAYERWIN;
                    map_select_next_r       = map_select_r;
                end   
            end   
            MG_PLAYERLOST: begin
                if (ready_next_w) 
                    mgStateNext_r = MG_GAMEOVER;
                else 
                    mgStateNext_r = MG_PLAYERLOST;
                map_select_next_r = map_select_r;    
            end 
            MG_GAMEOVER: begin
                // restart game from level 1 
                if(rvs_e_w ) begin            
                    mgStateNext_r       = MG_INIT;
                    player_reset_next_r = TRUE;
                    map_select_next_r   = 0;
                end
                else if (fwd_e_w) begin 
                    mgStateNext_r               = MG_LEVEL_LOADING;
                    game_level_transition_next_r= TRUE;
                    map_select_next_r           = map_select_r;
                end 
                // remain on game over screen 
                else begin
                    mgStateNext_r = MG_GAMEOVER;
                    //map_select_next_r = map_select_next_r;
                end            
            
            end    
            default : begin 
                player_reset_next_r      = FALSE;
                mgStateNext_r            = MG_INIT; 
                map_select_next_r        = 0;
            end        
        endcase   
end
assign bot_fire_o = bot_fire_w;
assign game_reset_w = player_reset_next_r || rst_i;
assign game_level_transition_w = game_level_transition_r || game_reset_w;
assign map_select_w = map_select_r;
assign difficulty_sel_w = difficulty_sel_r;
assign mgState_w = mgStateCurr_r;


endmodule
