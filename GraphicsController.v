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

module GraphicsController #(MG_STATEBITS=3)
(
    input clk_i, rst_i,
    input [10:0] px_i, py_i, 
    input fwd_i, rvs_i, jump_i, mid_i,
    input disp_active_i, screenRefresh_i,
    input [MG_STATEBITS-1:0] gameState_i,
    output [11:0] color_o
    );
 
 // PARAMETERS      
 localparam BLACK           = 0;  
 localparam BLUE            = 12'b0000_0000_1111;
 localparam WHITE           = 12'b1111_1111_1111;
 
 localparam MG_INIT          = 3'b000,
            MG_SPLASH_SCRN   = 3'b001, 
            MG_PLAY_LEVEL    = 3'b010,
            MG_BOSS_LEVEL    = 3'b011,
            MG_PLAYERWIN     = 3'b100, 
            MG_PLAYERLOST    = 3'b101,  
            MG_GAMEOVER      = 3'b110;

localparam LOGO_W            = 64;
localparam LOGO_H            = 48;
localparam LOGO_X            = 180;
localparam LOGO_Y            = 64;
localparam LOGOSCALE         = 4;
 //localparam TEXTSCALE       = 4;        // limited to powers of two for simplicity
 
 // REGISTERS
//----------
reg [11:0] color_r;

// WIRES
wire [11:0] char_color_w, text_color_w, game_map_color_w, logo_color_w;
wire screen_refresh_w, char_body_w, char_active_w, map_active_w, text_active_w, logo_active_w;
wire [8:0] ht_upper_w, ht_lower_w;
wire [5:0] logoCol_w; 
wire [6:0] logoRow_w;
wire [10:0] logoX_w, logoY_w;
wire [11:0] logoAddr_w;
reg  [6:0] logoShift_r = 0;  

reg [7:0] logoShift_LUT [7:0];

//////////////////////////////////////////////////////////////////////////////////
// DRAW LOGO DURING SPLASH SCREEN
initial begin
    // second nibble of LUT is x inc
    // first nibble of LUT is y inc
    logoShift_LUT[0] = 8'h4_4;
    logoShift_LUT[1] = 8'h8_0;
    logoShift_LUT[2] = 8'hC_4;
    logoShift_LUT[3] = 8'hF_8;
    logoShift_LUT[4] = 8'hC_C;
    logoShift_LUT[5] = 8'h8_F;
    logoShift_LUT[6] = 8'h4_C;
    logoShift_LUT[7] = 8'h0_8;
end

// basic roll-over counter to increment start position of MOON logo for basic animation during splash screen
always @(posedge clk_i)
    if (rst_i) begin
        logoShift_r <= 0;
    end
    else begin
        if(screenRefresh_i)
            logoShift_r <= logoShift_r + 1;
    end 
// use upper bits of logoShift_r as a 'slow clock' to incrememnt LUT
    // select x / y nibbles for x / y addresses
assign logoX_w          = LOGO_X + logoShift_LUT[logoShift_r[6:4]][7:4];
assign logoY_w          = LOGO_Y + logoShift_LUT[logoShift_r[6:4]][3:0];

assign logo_active_w    = (gameState_i == MG_SPLASH_SCRN) && 
                          (px_i > logoX_w) && (px_i < logoX_w + LOGO_W*LOGOSCALE + 1) && 
                          (py_i > logoY_w) && (py_i < logoY_w + LOGO_H*LOGOSCALE + 1) ? 1 : 0;

assign logoCol_w        = (px_i - logoX_w) >> (LOGOSCALE>>1);
assign logoRow_w        = (py_i - logoY_w) >> (LOGOSCALE>>1);

assign logoAddr_w       = {logoRow_w, logoCol_w};

//////////////////////////////////////////////////////////////////////////////////    
 //////////////////////////////////////////////////////////////////////////////////
// SUB-MODULES
//------------
//
// bg controller

// map controller
//map_engine #(.GND_LVL(351))
//            ME1 (.clk_i(clk_i), .rst_i(rst_i), .disp_active_i(disp_active_i), .fwd_i(fwd_i), .rvs_i(rvs_i),
//                 .px_i(px_i), .py_i(py_i), .map_disp_active(map_active_w), .scrn_refresh(screen_refresh_w), .char_body(char_body_w),
//				 .ht_upper(ht_upper_w), .ht_lower(ht_lower_w), 
//                 .color_o(game_map_color_w));

//character_controller CC1 (.clk_i(clk_i), .rst_i(rst_i), .disp_active(disp_active_i), .fwd(fwd_i), .rvs(rvs_i), .jump(jump_i),
//                          .scrn_refresh(screen_refresh_w), .char_body(char_body_w), .ht_upper(ht_upper_w), .ht_lower(ht_lower_w), 
//                          .pix_x(px_i), .pix_y(py_i), .character_active(char_active_w), 
//                          .color_o(char_color_w));

// char controller

// text controller   
MoonGameTextController #(.MG_STATEBITS(MG_STATEBITS)) 
    MGTC (.clk_i(clk_i), .rst_i(rst_i), .px_i(px_i), .py_i(py_i),.gameState_i(gameState_i), .textActive_o(text_active_w), .color_o(text_color_w));
    
MoonGameLogo_rom MGLR (.clk_i(clk_i), .addr(logoAddr_w), .color_o(logo_color_w));       
//////////////////////////////////////////////////////////////////////////////////
// ASSIGN COLOR BASED ON ACTIVE GAME OBJECT
always@(*) begin
    if(~disp_active_i) begin
        color_r <= BLACK;
    end
    else if (logo_active_w) begin
        color_r <= logo_color_w;
    end    
    else if (text_active_w) begin
        color_r <= text_color_w;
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