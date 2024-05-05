`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/11/2023 07:38:17 PM
// Design Name: 
// Module Name: top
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


module MoonGame_TopModule(
    input clk_i, rst_i, BTNR_i, BTNL_i, BTNU_i, BTNC_i,
    output hsync_o, vsync_o,
    output [3:0] red_o, grn_o, blu_o 
    );
    
// clocks 
wire clk_25MHz, clk_1k_o, clk_char_o;
// buttons
wire fwd_w, rvs_w, jump_w, mid_w, scrn_refresh_w, char_active_w, char_body_w;  
// VGA wires
wire[10:0] xcol_w, yrow_w; 
wire disp_active_w;
// module color outputs
wire[11:0] color_w, gnd_color, char_color;
wire[1:0] offset_cnt;  
wire [8:0] ht_upper, ht_lower;
  
  
//- VGA CONTROLLER -//    
vga_top VGA1(.clk_i(clk_i), .rst_i(rst_i), .hsync_o(hsync_o), .vsync_o(vsync_o),
             .clk_o(clk_25MHz), .disp_active(disp_active_w), .xcol_o(xcol_w), .yrow_o(yrow_w)); 
             
//- GAME CLOCKS -//
// input :  25MHz clock
// outputs: 1kHz, slower clock TBD
MoonGameClocks GC1 (.clk_i(clk_25MHz), .rst_i(rst_i), .clk_1k_o(clk_1k_o), .clk_scroll_o(clk_char_o)); 

//- GAME ENGINE -//
// controls game states, contains graphics controller, text controller
// inputs: 25MHz & 1kHz clks, rst, x/y pixel, disp active signal, user buttons
// outputs: game states, color from graphics controller
MoonGameController MGC (.clkMain_i(clk_25MHz), .clk1kHz_i(clk_1k_o), .rst_i(rst_i), 
                        .px_i(xcol_w), .py_i(yrow_w),
                        .fwd_i(fwd_w), .rvs_i(rvs_w), .jump_i(jump_w), .mid_i(mid_w),
                        .disp_active_i(disp_active_w), .color_o(color_w));

//- PLAYER CONTROLS -//
// debounces BASYS3 user buttons
// inputs: clk, buttons
// outputs: debounced signals
PlayerControls PC(.clk_i(clk_1k_o), .rst_i(rst_i), 
                  .btnr_i(BTNR_i), .btnl_i(BTNL_i), .btnt_i(BTNU_i), .btnm_i(BTNC_i),
                  .fwd_o(fwd_w), .rvs_o(rvs_w), .jump_o(jump_w), .mid_o(mid_w));
                  
/*                  
map_engine #(.GND_LVL(351))
            ME1 (.clk_i(clk_25MHz), .rst_i(rst_i), .clk_slo(clk_char_o), .disp_active(disp_active), .fwd(fwd), .rvs(rvs),
                 .pix_x(xcol_w), .pix_y(yrow_w), .map_disp_active(map_disp_active), .scrn_refresh(scrn_refresh), .char_body(char_body),
				 .ht_upper(ht_upper), .ht_lower(ht_lower), 
                 .color_o(gnd_color));

character_controller CC1 (.clk_i(clk_25MHz), .rst_i(rst_i), .disp_active(disp_active), .fwd(fwd), .rvs(rvs), .jump(jump),
                          .scrn_refresh(scrn_refresh), .char_body(char_body), .ht_upper(ht_upper), .ht_lower(ht_lower), 
                          .pix_x(xcol_w), .pix_y(yrow_w), .character_active(char_active), 
                          .color_o(char_color));

*/
			 
 
/*
assign color = (char_active)	 ? char_color :
			   (map_disp_active) ? gnd_color  : 
               //(disp_active) ? 12'hf0f : 
               12'h000;
*/
assign red_o = color_w[11:8];
assign grn_o = color_w[7:4];
assign blu_o = color_w[3:0];      
                
endmodule
