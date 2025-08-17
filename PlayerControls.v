`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/04/2024 07:07:04 PM
// Design Name: 
// Module Name: PlayerControls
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


module PlayerControls(
    input clk_i, en_i, rst_i, btnr_i, btnl_i, btnt_i, btnm_i,
    output fwd_o, rvs_o, jump_o, mid_o
    );

btn_db DB1 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(btnr_i), .btn_db_o(fwd_o));  // debounce right button
btn_db DB2 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(btnl_i), .btn_db_o(rvs_o));  // debounce left button
btn_db DB3 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(btnt_i), .btn_db_o(jump_o)); // debounce top button    
btn_db DB4 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(btnm_i), .btn_db_o(mid_o)); // debounce top button    
    
endmodule
