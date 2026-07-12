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
    output [11:0] color_o
    );
   

           
// GAME PARAMETERS           
localparam INIT_HEALTH = 2'b11;

// REGISTERS
//----------
// state registers
wire game_reset_w;
reg player_reset_r;
reg [MG_STATEBITS-1:0] mgStateCurr_r = MG_INIT,
                       mgStateNext_r;

// player health
reg [1:0] playerHealthCurr_r = INIT_HEALTH,
          playerHealthNext_r;

// WIRES
wire [MG_STATEBITS-1:0] mgState_w;
wire [PLAYER_MAX_DAMAGE-1:0] damage_w;
wire endOfMap_w;
wire [1:0] playerHealthCurr_w;
wire rvs_en_w, fwd_en_w;
reg[10:0] px_r, py_r;

wire moonROM_busy_w;
wire ready_next_w;

reg fwd_p, rvs_p, jump_p, mid_p;
wire fwd_e_w, rvs_e_w, jump_e_w, mid_e_w;
assign fwd_e_w  =  fwd_i & ~fwd_p;
assign rvs_e_w  =  rvs_i & ~rvs_p;
assign jump_e_w = jump_i & ~jump_p;
assign mid_e_w  =  mid_i & ~mid_p;
//////////////////////////////////////////////////////////////////////////////////
// SUB-MODULES
//------------

// graphics engine
GraphicsController GCTLR (.clk_i(clkMain_i), .clk100MHz_i(clk100MHz_i), .rst_i(game_reset_w), 
                          .px_i(px_r), .py_i(py_r),
                          .fwd_i(fwd_i), .rvs_i(rvs_i), .jump_i(jump_i), .mid_i(mid_i),
                          .screenRefresh_i(screenRefresh_i),
                          .disp_active_i(disp_active_i), .moonROM_busy_o(moonROM_busy_w),
                          .damage_o(damage_w),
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
            mgStateCurr_r       <= MG_INIT;
            playerHealthCurr_r  <= INIT_HEALTH;
            fwd_p <= 1'bx;
            rvs_p <= 1'bx;
            jump_p<= 1'bx;
            mid_p <= 1'bx;
        end
        else begin
            fwd_p <= fwd_i;
            rvs_p <= rvs_i;
            jump_p<= jump_i;
            mid_p <= mid_i;
            
            mgStateCurr_r <= mgStateNext_r;
            playerHealthCurr_r <= playerHealthNext_r;
        end
end       

//////////////////////////////////////////////////////////////////////////////////
// game state logic
always @(*) begin
    
    // maintain current gameplay registers by default
        //mgStateNext_r <= mgStateCurr_r;
        playerHealthNext_r = playerHealthCurr_r;
        player_reset_r= FALSE;
        // game logic
        case(mgStateCurr_r) 
            MG_INIT: begin
                mgStateNext_r = MG_SPLASH_SCRN;
            end        
            MG_SPLASH_SCRN: begin
                // PRESS ANY BUTTON TO GO TO NEXT STATE 
                if((fwd_e_w || rvs_e_w || jump_e_w || mid_e_w) && (~moonROM_busy_w)) begin            
                    mgStateNext_r = MG_MSG_SCRN;
                end
                else begin
                    mgStateNext_r = MG_SPLASH_SCRN;
                end
            end 
            MG_MSG_SCRN :begin 
                // PRESS ANY BUTTON TO PLAY GAME
                if((fwd_e_w || rvs_e_w || jump_e_w || mid_e_w)) begin            
                    mgStateNext_r = MG_PLAY_LEVEL;
                end
                else begin               
                    mgStateNext_r = MG_MSG_SCRN;
                end        
            end 
            MG_PLAY_LEVEL: begin
                if(damage_w == 0) begin 
                    mgStateNext_r = MG_PLAYERLOST;
                end 
                else if (endOfMap_w) begin 
                    mgStateNext_r = MG_PLAYERWIN;
                end 
                else begin 
                    mgStateNext_r = MG_PLAY_LEVEL;
                end     
            end  
            MG_BOSS_LEVEL: begin
                mgStateNext_r = MG_PLAY_LEVEL;
            end  
            MG_PLAYERWIN: begin
                if(ready_next_w && (fwd_e_w || rvs_e_w || jump_e_w || mid_e_w)) begin            
                    mgStateNext_r = MG_INIT;
                    player_reset_r= TRUE;
                end
                else begin
                    mgStateNext_r = MG_PLAYERWIN;
                end   
            end   
            MG_PLAYERLOST: begin
                if (ready_next_w) 
                    mgStateNext_r = MG_GAMEOVER;
                else 
                    mgStateNext_r = MG_PLAYERLOST;
            end 
            MG_GAMEOVER: begin
                if((fwd_e_w || rvs_e_w || jump_e_w || mid_e_w)) begin            
                    mgStateNext_r = MG_INIT;
                    player_reset_r= TRUE;
                end
                else begin
                    mgStateNext_r = MG_GAMEOVER;
                end            
            
            end    
            default : begin 
                mgStateNext_r = MG_INIT;    
            end        
        endcase   
end
assign game_reset_w = player_reset_r || rst_i;
assign mgState_w = mgStateCurr_r;
assign playerHealthCurr_w = playerHealthCurr_r;


endmodule
