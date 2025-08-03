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


module MoonGameController(
    input clkMain_i, clk1kHz_i, rst_i, 
    input [10:0] px_i, py_i,    // x = cols, y = rows
    input fwd_i, rvs_i, jump_i, mid_i,
    input screenRefresh_i, disp_active_i,
    output [11:0] color_o
    );
   
//-- GAME STATES --//
localparam MG_STATEBITS    = 3;

localparam MG_INIT          = 3'b000,
           MG_SPLASH_SCRN   = 3'b001, 
           MG_PLAY_LEVEL    = 3'b010,
           MG_BOSS_LEVEL    = 3'b011,
           MG_PLAYERWIN     = 3'b100, 
           MG_PLAYERLOST    = 3'b101,  
           MG_GAMEOVER      = 3'b110;
           
// GAME PARAMETERS           
localparam INIT_HEALTH = 2'b11;

// REGISTERS
//----------
// state registers
reg [MG_STATEBITS-1:0] mgStateCurr_r = MG_INIT,
                       mgStateNext_r;

// player health
reg [1:0] playerHealthCurr_r = INIT_HEALTH,
          playerHealthNext_r;

// WIRES
wire [MG_STATEBITS-1:0] mgState_w;
wire [1:0] playerHealthCurr_w;
wire rvs_en_w, fwd_en_w;
//////////////////////////////////////////////////////////////////////////////////
// SUB-MODULES
//------------

// graphics engine
GraphicsController #(.MG_STATEBITS(MG_STATEBITS))
                    GC (.clk_i(clkMain_i), .rst_i(rst_i), 
                       .px_i(px_i), .py_i(py_i),
                       .fwd_i(fwd_i), .rvs_i(rvs_i), .jump_i(jump_i), .mid_i(mid_i),
                       .screenRefresh_i(screenRefresh_i),
                       .disp_active_i(disp_active_i),
                       .gameState_i(mgState_w), .color_o(color_o));

// L/R controller

// collision controller

//////////////////////////////////////////////////////////////////////////////////
// GAME STATE MACHINE
//////////////////////////////////////////////////////////////////////////////////
  
// synchronous next-state assignment
always@(posedge clkMain_i) begin
        if (rst_i) begin
            mgStateCurr_r <= MG_INIT;
            playerHealthCurr_r <= INIT_HEALTH;
        end
        else begin
            mgStateCurr_r <= mgStateNext_r;
            playerHealthCurr_r <= playerHealthNext_r;
        end
end       

//////////////////////////////////////////////////////////////////////////////////
// game state logic
always @(*) begin
    // maintain current gameplay registers by default
    mgStateNext_r <= mgStateCurr_r;
    playerHealthNext_r <= playerHealthCurr_r;

    // game logic
    case(mgStateCurr_r) 
        MG_INIT: begin
            mgStateNext_r <= MG_SPLASH_SCRN;
        end        
        MG_SPLASH_SCRN: begin
            // PRESS ANY BUTTON TO PLAY GAME
            if(fwd_i || rvs_i || jump_i || mid_i) begin            
                mgStateNext_r <= MG_PLAY_LEVEL;
            end
            else begin
                mgStateNext_r <= MG_SPLASH_SCRN;
            end
        end 
        MG_PLAY_LEVEL: begin
            mgStateNext_r <= MG_PLAY_LEVEL;
        end  
        MG_BOSS_LEVEL: begin
            mgStateNext_r <= MG_PLAY_LEVEL;
        end  
        MG_PLAYERWIN: begin
            mgStateNext_r <= MG_PLAY_LEVEL;
        end   
        MG_PLAYERLOST: begin
            mgStateNext_r <= MG_PLAY_LEVEL;
        end 
        MG_GAMEOVER: begin
            mgStateNext_r <= MG_PLAY_LEVEL;
        end    
        default : begin 
            mgStateNext_r <= MG_INIT;    
        end        
    endcase
end

assign mgState_w = mgStateCurr_r;
assign playerHealthCurr_w = playerHealthCurr_r;


endmodule
