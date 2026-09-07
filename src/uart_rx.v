`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 07/24/26
// Design Name: 
// Module Name: uart_rx
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments: Developed using https://nandland.com/uart-serial-port-module/ as a reference 
// 
//////////////////////////////////////////////////////////////////////////////////


module uart_rx 
#(parameter SYS_CLK_RATE = 100000000, BAUD_RATE = 115200)
    (
    input   clk_i,
    input   rx_i,
    output  rx_rdy_o,
    output [7:0] rx_data_o
    
    );
localparam RX_IDLE      = 3'b000,
           RX_START     = 3'b001,
           RX_RCV       = 3'b010,
           RX_STOP      = 3'b011,
           RX_DONE      = 3'b100;
          
localparam BAUD_CLK     = SYS_CLK_RATE/BAUD_RATE;          

// input registers 
reg rx_in_r             = 1'b1, 
    rx_in_prev_r        = 1'b1;
wire rx_start_w;

reg [9:0] baud_cnt_r    = 0;    // baud counter 
reg [2:0] rx_data_index = 0;    // data index 0-7

reg [7:0] rx_data_buf_r = 0;    // 8 bit buffer
reg rx_data_rdy_r       = 0;

reg [2:0] UART_RX_ST    = RX_IDLE;

always @(posedge clk_i) begin 
    rx_in_r                         <= rx_i;
    rx_in_prev_r                    <= rx_in_r;
    
    case(UART_RX_ST)  
        
        RX_IDLE : begin                    
            if (rx_start_w) begin 
                UART_RX_ST          <= RX_START;
            end 
            else begin 
                UART_RX_ST          <= RX_IDLE;           
            end    
            baud_cnt_r              <= 0;
            rx_data_rdy_r           <= 0;
            rx_data_index           <= 0;            
        end 
        RX_START: begin 
            if (baud_cnt_r == (BAUD_CLK - 1)/2) begin // sample in middle of bit 
                if (rx_in_prev_r == 0) begin 
                    baud_cnt_r      <= 0;
                    UART_RX_ST      <= RX_RCV; 
                end     
                else    
                    UART_RX_ST      <= RX_IDLE;  // invalid start bit, return to idle       
            end     
            else begin  
                baud_cnt_r          <= baud_cnt_r + 1;
                UART_RX_ST          <= RX_START;
            end 
        end 
        RX_RCV  : begin 
            if (baud_cnt_r < BAUD_CLK - 1) begin
                baud_cnt_r          <= baud_cnt_r + 1;
                UART_RX_ST          <= RX_RCV; 
            end 
            else begin    
                baud_cnt_r          <= 0;
                rx_data_buf_r[rx_data_index] <=  rx_in_prev_r;  
                if (rx_data_index < 7) begin 
                    UART_RX_ST      <= RX_RCV;   
                    rx_data_index   <= rx_data_index + 1;                   
                end
                else begin 
                    UART_RX_ST      <= RX_STOP;   
                    rx_data_index   <= 0;               
                end          
            end 
       
        end 
        RX_STOP : begin 
            if (baud_cnt_r < BAUD_CLK - 1) begin
                baud_cnt_r          <= baud_cnt_r + 1;
                UART_RX_ST          <= RX_STOP;  
            end     
            else begin 
                baud_cnt_r          <= 0;
                rx_data_rdy_r       <= 1;
                UART_RX_ST          <= RX_DONE;                 
            end 
        end 
        default : begin 
            UART_RX_ST              <= RX_IDLE;
            rx_data_rdy_r           <= 0;
            baud_cnt_r              <= 0;
        end 
    endcase     
        
end 
    
assign rx_start_w   = ~rx_in_r && ~rx_in_prev_r;    // data in has falling edge 
assign rx_rdy_o     = rx_data_rdy_r;
assign rx_data_o    = rx_data_buf_r;
 
endmodule     