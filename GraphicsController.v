`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/05/2024
// Design Name: 
// Module Name: Graphics Controller
// Project Name: Moon Game  
// Target Devices: Basys3
// Tool Versions: 
// Description: 
// 
//////////////////////////////////////////////////////////////////////////////////

module GraphicsController(
    input clk_i, rst_i,
    input [10:0] px_i, py_i, 
    input fwd_i, rvs_i, jump_i, mid_i,
    input disp_active_i,
    input [2:0] gameState_i,
    output [11:0] color_o
    );
 
 // PARAMETERS      
 localparam BLACK = 0;   
 localparam MG_INIT          = 3'b000,
            MG_SPLASH_SCRN   = 3'b001, 
            MG_PLAY_LEVEL    = 3'b010,
            MG_BOSS_LEVEL    = 3'b011,
            MG_PLAYERWIN     = 3'b100, 
            MG_PLAYERLOST    = 3'b101,  
            MG_GAMEOVER      = 3'b110;
 
 // REGISTERS
//----------
reg [11:0] color_r;

// WIRES
wire [11:0] char_color_w, game_map_color_w;
wire screen_refresh_w, char_body_w, char_active_w, map_active_w;
wire [8:0] ht_upper_w, ht_lower_w;
 
 //////////////////////////////////////////////////////////////////////////////////
// SUB-MODULES
//------------
// bg controller

// map controller
map_engine #(.GND_LVL(351))
            ME1 (.clk_i(clk_i), .rst_i(rst_i), .disp_active_i(disp_active_i), .fwd_i(fwd_i), .rvs_i(rvs_i),
                 .px_i(px_i), .py_i(py_i), .map_disp_active(map_active_w), .scrn_refresh(screen_refresh_w), .char_body(char_body_w),
				 .ht_upper(ht_upper_w), .ht_lower(ht_lower_w), 
                 .color_o(game_map_color_w));

character_controller CC1 (.clk_i(clk_i), .rst_i(rst_i), .disp_active(disp_active_i), .fwd(fwd_i), .rvs(rvs_i), .jump(jump_i),
                          .scrn_refresh(screen_refresh_w), .char_body(char_body_w), .ht_upper(ht_upper_w), .ht_lower(ht_lower_w), 
                          .pix_x(px_i), .pix_y(py_i), .character_active(char_active_w), 
                          .color_o(char_color_w));

// char controller

// text controller   

//////////////////////////////////////////////////////////////////////////////////
// ASSIGN COLOR BASED ON ACTIVE GAME OBJECT
always@(*) begin
    if(~disp_active_i) begin
        color_r <= BLACK;
    end
    else if(gameState_i == MG_SPLASH_SCRN) begin
        color_r <= BLACK;
    end
    else if(char_active_w) begin
        color_r <= char_color_w;
    end
    else if(map_active_w) begin
        color_r <= game_map_color_w;
    end
    else begin
        color_r <= BLACK;
    end
end

assign color_o = color_r;

endmodule