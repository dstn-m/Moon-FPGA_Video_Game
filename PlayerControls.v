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
    output fwd_o, rvs_o, jump_o, mid_o, rst_o
    );
reg fwd_r = 0, rvs_r = 0, jump_r = 0, mid_r = 0;
reg [3:0] rst_r;
wire fwd_w, rvs_w, jump_w, mid_w, rst_w;

btn_db DB1 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(btnr_i), .btn_db_o(fwd_w));  // debounce right button
btn_db DB2 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(btnl_i), .btn_db_o(rvs_w));  // debounce left button
btn_db DB3 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(btnt_i), .btn_db_o(jump_w)); // debounce top button    
btn_db DB4 (.clk_i(clk_i), .en_i(en_i), .rst_i(rst_i), .btn_i(btnm_i), .btn_db_o(mid_w)); // debounce top button   


integer i;
always @(posedge clk_i) begin
    if(rst_w) begin 
        fwd_r   <= 0;
        rvs_r   <= 0;
        jump_r  <= 0;
        mid_r   <= 0;
        rst_r   <= 0;
    end 
    else begin
        fwd_r   <= fwd_w;
        rvs_r   <= rvs_w;
        jump_r  <= jump_w;
        mid_r   <= mid_w; 
        rst_r[0]<= rst_i;
        for (i = 1; i < 3; i = i + 1) begin
            rst_r[i] <= rst_r[i-1];
        end 
   
    end 
end  
assign rst_w = &rst_r;
assign fwd_o  = fwd_r; 
assign rvs_o  = rvs_r;
assign jump_o = jump_r;
assign mid_o  = mid_r;  
assign rst_o  = rst_w;
    
endmodule
