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


module MoonGame_TopModule #(
                            `include "MoonGameParams.v"
                            )
    (
    input clk_i, rst_i, BTNR_i, BTNL_i, BTNU_i, BTNC_i,
    input fire_btn_n_i, scrn_right_n_i, jump_n_i, scrn_left_n_i,
    output hsync_o, vsync_o,
    output audioPWM_o, //audioPWM_n_o,
    output [3:0] red_o, grn_o, blu_o 
    );
    
// clocks 
wire clk_25MHz, en_1kHz_w, clk_char_o;
// buttons
wire fwd_w, rvs_w, jump_w, mid_w, rst_w;
wire fire_btn_w, fwd_btn_w, rvs_btn_w, jump_btn_w;
wire fire_cmb_w, fwd_cmb_w, rvs_cmb_w, jump_cmb_w; 
wire scrn_refresh_w, char_active_w, char_body_w;  
// VGA wires
wire[10:0] px_w, py_w; 
wire disp_active_w, screenRefresh_w;
// module color outputs
wire[11:0] color_w, gnd_color, char_color;
wire[1:0] offset_cnt;  
wire [8:0] ht_upper, ht_lower;
wire bot_fire_w;
wire clk_buf_w;  
///////////////////////////////////
//- CLOCK BUFFER -//  
// IBUF: Single-ended Input Buffer
//       7 Series
// Xilinx HDL Language Template, version 2025.1 
IBUF #(
   .IBUF_LOW_PWR("TRUE"),   // Low power (TRUE) vs. performance (FALSE) setting for referenced I/O standards
   .IOSTANDARD("DEFAULT")   // Specify the input I/O standard
) IBUF_inst (
   .O(clk_buf_w),           // Buffer output
   .I(clk_i)                // Buffer input (connect directly to top-level port)
); 
/////////////////////////////////// 
//- VGA CONTROLLER -//    
vga_controller VGA1(.clk_i(clk_25MHz), .rst_i(rst_w), .hsync_o(hsync_o), .vsync_o(vsync_o),
             //.clk_o(clk_25MHz), 
             .disp_active(disp_active_w), .px_o(px_w), .py_o(py_w)); 
///////////////////////////////////             
//- GAME CLOCKS -//
// input :  25MHz clock
// outputs: 1kHz, slower clock TBD
  MoonGameClockWizard_1 MGC2
   (
    // Clock out ports
    .CLK_25MHZ_O(clk_25MHz),    // output CLK_25MHZ_O
    .CLK_5MHZ_O(CLK_5MHZ_O),    // output CLK_5MHZ_O
    // Status and control signals
    .reset(rst_w),              // input reset
    .locked(locked),            // output locked
    // Clock in ports
    .clk_in1(clk_buf_w));       // input clk_in1

MoonGameClocks GC1 (.clk_i(clk_buf_w), .rst_i(rst_w), .en_1kHz_o(en_1kHz_w));// .clk_scroll_o(clk_char_o)); 
///////////////////////////////////
//- GAME ENGINE -//
// controls game states, contains graphics controller, text controller
// inputs: 25MHz & 1kHz clks, rst, x/y pixel, disp active signal, user buttons
// outputs: game states, color from graphics controller
MoonGameController MGC (.clkMain_i(clk_25MHz), .clk100MHz_i(clk_buf_w), .rst_i(rst_w), 
                        .px_i(px_w), .py_i(py_w),
                        .screenRefresh_i(screenRefresh_w),
                        .fwd_i(fwd_cmb_w), .rvs_i(rvs_cmb_w), .jump_i(jump_cmb_w), .mid_i(fire_cmb_w),
                        .bot_fire_o(bot_fire_w),
                        .disp_active_i(disp_active_w), .color_o(color_w));
///////////////////////////////////
//- PLAYER CONTROLS -//
// debounces BASYS3 user buttons
// inputs: clk, buttons
// outputs: debounced signals
PlayerControls PC(.clk_i(CLK_5MHZ_O), .en_i(en_1kHz_w), .rst_i(rst_w), 
                  .btnr_i(BTNR_i), .btnl_i(BTNL_i), .btnt_i(BTNU_i), .btnm_i(BTNC_i),
                  .fire_btn_n_i(fire_btn_n_i), .scrn_right_n_i(scrn_right_n_i), 
                  .jump_n_i(jump_n_i), .scrn_left_n_i(scrn_left_n_i),
                  .fwd_o(fwd_w), .rvs_o(rvs_w), .jump_o(jump_w), .mid_o(mid_w),
                  .fire_o(fire_btn_w), .fwd_btn_o(fwd_btn_w), 
                  .rvs_btn_o(rvs_btn_w), .jump_btn_o(jump_btn_w));
                  
assign fire_cmb_w = fire_btn_w  | mid_w; 
assign jump_cmb_w = jump_w      | jump_btn_w;
assign fwd_cmb_w  = fwd_w       | fwd_btn_w;
assign rvs_cmb_w  = rvs_w       | rvs_btn_w;    
                  
/*                  
map_engine #(.GND_LVL(351))
            ME1 (.clk_i(clk_25MHz), .rst_i(rst_i), .clk_slo(clk_char_o), .disp_active(disp_active), .fwd(fwd), .rvs(rvs),
                 .pix_x(px_w), .pix_y(py_w), .map_disp_active(map_disp_active), .scrn_refresh(scrn_refresh), .char_body(char_body),
				 .ht_upper(ht_upper), .ht_lower(ht_lower), 
                 .color_o(gnd_color));

character_controller CC1 (.clk_i(clk_25MHz), .rst_i(rst_i), .disp_active(disp_active), .fwd(fwd), .rvs(rvs), .jump(jump),
                          .scrn_refresh(scrn_refresh), .char_body(char_body), .ht_upper(ht_upper), .ht_lower(ht_lower), 
                          .pix_x(px_w), .pix_y(py_w), .character_active(char_active), 
                          .color_o(char_color));

*/
			 
//- AUDIO ENGINE -//
// Utilizes a PWM-based DAC to play stored audio files
AudioPWM_Top AGEN(
     .clk100MHz_i(clk_buf_w), .rst_i(rst_i), .trigger_i(fire_cmb_w), .jump_i(jump_cmb_w),
     .screenRefresh_i(screenRefresh_w),
     .bot_fire_i(bot_fire_w),
     .audioPWM_o(audioPWM_o), .audioPWM_n_o(audioPWM_n_o));

/*
assign color = (char_active)	 ? char_color :
			   (map_disp_active) ? gnd_color  : 
               //(disp_active) ? 12'hf0f : 
               12'h000;
*/
///////////////////////////////////
// synchronize the reset signal 
localparam RST_STAGES = 2;
reg [RST_STAGES:0] rst_r;

always @(posedge clk_buf_w) begin
    rst_r[0]<= rst_i;
    rst_r[1] <= rst_r[0];
    rst_r[2] <= rst_r[1];
end 
assign rst_w = rst_r[RST_STAGES];

assign screenRefresh_w = (px_w == MAX_X_CNT) && (py_w == MAX_Y_CNT + 1);

assign red_o = color_w[11:8];
assign grn_o = color_w[7:4];
assign blu_o = color_w[3:0];      
                
endmodule
