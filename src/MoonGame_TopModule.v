`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/11/2023 07:38:17 PM
// Design Name: 
// Module Name: MoonGame_TopModule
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
    input clk_i, rst_i,                                             // sys clk and reset pins (rst_i tied to lower on-board button)
    input BTNR_i, BTNL_i, BTNU_i, BTNC_i,                           // on-board BASYS-3 buttons 
    input fire_btn_n_i, scrn_right_n_i, jump_n_i, scrn_left_n_i,    // external buttons wired to PMOD
    input uart_rx_i,                                                // uart commands from game controller 
    output audioPWM_o,                                              // audio output from DAC module
    output reg [7:0] led_o,                                         // led outputs - tied to uart inputs 
    output hsync_o, vsync_o,                                        // vga sync signals 
    output [3:0] red_o, grn_o, blu_o                                // vga color signals 
    );
    
// clocks 
wire clk_25MHz, en_1kHz_w;
// buttons
wire fwd_w, rvs_w, jump_w, mid_w, rst_w;
wire fire_btn_w, fwd_btn_w, rvs_btn_w, jump_btn_w;
wire fire_cmb_w, fwd_cmb_w, rvs_cmb_w, jump_cmb_w; 
// VGA wires
wire[10:0] px_w, py_w; 
wire disp_active_w, screenRefresh_w;
// module color outputs
wire[11:0] color_w;
// misc wires 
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

MoonGameClocks GC1 (.clk_i(clk_buf_w), .rst_i(rst_w), .en_1kHz_o(en_1kHz_w)); // creates 1 kHz enable signal for debouncer 
///////////////////////////////////
//- GAME ENGINE -//
// controls game states, contains graphics controller, text controller
// inputs: 100 MHz clk, rst, x/y pixel, disp active signal, user buttons
// outputs: game states, color from graphics controller, bot fire signal (used for audio)
MoonGameController MGC (.clk100MHz_i(clk_buf_w), .rst_i(rst_w), 
                        .px_i(px_w), .py_i(py_w),
                        .screenRefresh_i(screenRefresh_w),
                        .fwd_i(fwd_cmb_w), .rvs_i(rvs_cmb_w), .jump_i(jump_cmb_w), .mid_i(fire_cmb_w),
                        .bot_fire_o(bot_fire_w),
                        .disp_active_i(disp_active_w), .color_o(color_w));
///////////////////////////////////
//- PLAYER CONTROLS -//
// debounces BASYS3 user buttons/ external buttons 
// inputs: clk, buttons
// outputs: debounced signals
PlayerControls PC(.clk_i(CLK_5MHZ_O), .en_i(en_1kHz_w), .rst_i(rst_w), 
                  .btnr_i(BTNR_i), .btnl_i(BTNL_i), .btnt_i(BTNU_i), .btnm_i(BTNC_i),
                  .fire_btn_n_i(fire_btn_n_i), .scrn_right_n_i(scrn_right_n_i), 
                  .jump_n_i(jump_n_i), .scrn_left_n_i(scrn_left_n_i),
                  .fwd_o(fwd_w), .rvs_o(rvs_w), .jump_o(jump_w), .mid_o(mid_w),
                  .fire_o(fire_btn_w), .fwd_btn_o(fwd_btn_w), 
                  .rvs_btn_o(rvs_btn_w), .jump_btn_o(jump_btn_w));
///////////////////////////////////        
//- AUDIO ENGINE -//
// Utilizes a variable-duty cycle PWM-based DAC to play stored audio files
AudioPWM_Top AGEN(
     .clk100MHz_i(clk_buf_w), .rst_i(rst_w), .trigger_i(fire_cmb_w), .jump_i(jump_cmb_w),
     .screenRefresh_i(screenRefresh_w),
     .bot_fire_i(bot_fire_w),
     .audioPWM_o(audioPWM_o), .audioPWM_n_o(audioPWM_n_o));                  
                  
///////////////////////////////////  
//- UART RECEIVER -//
localparam F_BIT    = 1,
           RVS_BIT  = 2,
           JMP_BIT  = 3,
           FWD_BIT  = 4,
           RST_BIT  = 7;
wire rx_rdy_w;
reg uart_f_r        = 0, 
    uart_j_r        = 0, 
    uart_rvs_r      = 0, 
    uart_fwd_r      = 0,
    uart_rst_r      = 0;     

wire [7:0] rx_data_w;  
uart_rx #(.SYS_CLK_RATE(100000000), .BAUD_RATE (115200)) URX 
         (.clk_i(clk_buf_w), .rx_i(uart_rx_i), .rx_rdy_o(rx_rdy_w), .rx_data_o(rx_data_w));   
// get uart controller input 
always @(posedge clk_buf_w) begin 
    if(rx_rdy_w) begin 
        led_o       <= rx_data_w;
        uart_f_r    <= rx_data_w[F_BIT]     ? TRUE : FALSE;
        uart_j_r    <= rx_data_w[JMP_BIT]   ? TRUE : FALSE;
        uart_rvs_r  <= rx_data_w[RVS_BIT]   ? TRUE : FALSE;
        uart_fwd_r  <= rx_data_w[FWD_BIT]   ? TRUE : FALSE;  
        uart_rst_r  <= rx_data_w[RST_BIT]   ? TRUE : FALSE;  
    end 
    else begin 
        uart_f_r    <= uart_f_r;
        uart_j_r    <= uart_j_r;
        uart_rvs_r  <= uart_rvs_r;
        uart_fwd_r  <= uart_fwd_r;  
        uart_rst_r  <= uart_rst_r;
    end 
end                   
///////////////////////////////////
// OR the various options for user inputs: includes
// on-board buttons, external buttons wired to PMOD, or
// input received by uart                                    
assign fire_cmb_w = fire_btn_w  | mid_w         | uart_f_r; 
assign jump_cmb_w = jump_w      | jump_btn_w    | uart_j_r;
assign fwd_cmb_w  = fwd_w       | fwd_btn_w     | uart_fwd_r;   
assign rvs_cmb_w  = rvs_w       | rvs_btn_w     | uart_rvs_r;   

///////////////////////////////////
// RESET SYNCHRONIZER
localparam RST_STAGES = 2;
reg [RST_STAGES:0] rst_r;

always @(posedge clk_buf_w) begin
    rst_r[0]<= rst_i;
    rst_r[1] <= rst_r[0];
    rst_r[2] <= rst_r[1];
end 
assign rst_w = rst_r[RST_STAGES] | uart_rst_r;  // OR the on-board reset button with uart reset command
///////////////////////////////////
assign screenRefresh_w = (px_w == MAX_X_CNT) && (py_w == MAX_Y_CNT + 1);
///////////////////////////////////
assign red_o = color_w[11:8];
assign grn_o = color_w[7:4];
assign blu_o = color_w[3:0];      
                
endmodule
