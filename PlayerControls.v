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
    input fire_btn_n_i, scrn_right_n_i, jump_n_i, scrn_left_n_i,
    output fwd_o, rvs_o, jump_o, mid_o, 
    output fire_o, fwd_btn_o, rvs_btn_o, jump_btn_o
    );
    
reg fwd_r = 0, rvs_r = 0, jump_r = 0, mid_r = 0;
wire fwd_w, rvs_w, jump_w, mid_w;

reg fire_r = 0, fwd_b_r = 0, rvs_b_r = 0, jump_b_r = 0;
wire fire_p_i, fire_w, fwd_p_i, rvs_p_i, jump_p_i;
wire fwd_b_w, rvs_b_w, jump_b_w;

btn_db DB1 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(btnr_i),     .btn_db_o(fwd_w));   // debounce right button
btn_db DB2 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(btnl_i),     .btn_db_o(rvs_w));   // debounce left button
btn_db DB3 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(btnt_i),     .btn_db_o(jump_w));  // debounce top button    
btn_db DB4 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(btnm_i),     .btn_db_o(mid_w));   // debounce top button   
btn_db DB5 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(fire_p_i),   .btn_db_o(fire_w));  // debounce external button 
btn_db DB6 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(fwd_p_i),    .btn_db_o(fwd_b_w)); // debounce external button 
btn_db DB7 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(rvs_p_i),    .btn_db_o(rvs_b_w)); // debounce external button 
btn_db DB8 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(jump_p_i),   .btn_db_o(jump_b_w)); // debounce external button 

integer i;
always @(posedge clk_i) begin
    if(rst_i) begin 
        fwd_r   <= 0;
        rvs_r   <= 0;
        jump_r  <= 0;
        mid_r   <= 0;
        
        fire_r  <= 0;
        fwd_b_r <= 0;
        rvs_b_r <= 0;
        jump_b_r<= 0;
    end 
    else begin
        fwd_r   <= fwd_w;
        rvs_r   <= rvs_w;
        jump_r  <= jump_w;
        mid_r   <= mid_w; 
        
        fire_r  <= fire_w;
        fwd_b_r <= fwd_b_w;
        rvs_b_r <= rvs_b_w;
        jump_b_r<= jump_b_w;        
    end 
end  

assign fire_p_i = ~fire_btn_n_i;
assign fwd_p_i  = ~scrn_right_n_i;
assign rvs_p_i  = ~scrn_left_n_i;
assign jump_p_i = ~jump_n_i;




// on board buttons 
assign fwd_o  = fwd_r; 
assign rvs_o  = rvs_r;
assign jump_o = jump_r;
assign mid_o  = mid_r; 

// external buttons 
assign fire_o       = fire_r;  
assign fwd_btn_o    = fwd_b_r; 
assign rvs_btn_o    = rvs_b_r;
assign jump_btn_o   = jump_b_r;
endmodule
