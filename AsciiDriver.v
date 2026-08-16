`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/03/2025 07:19:33 AM
// Design Name: 
// Module Name: AsciiDriver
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


module AsciiDriver 
    (
        input clk_i, 
        input [10:0] px_i, py_i, x0, y0,
        input [3:0] scale_i,
        input [5:0] charSelect_i, charWidth_i, charHeight_i,
        output textActive_o, color_o
    );
    

localparam C_H          = 7;
localparam C_W          = 5;

//wire [5:0] charHeight, charWidth;
wire [7:0] charData_w, charAddr_w;
wire [2:0] charRow_w;
wire [7:0] charCol_w; 


//-- ROM --//
// chars are stored rotated to the right 90 degrees. Invert row/column assignments when addressing
MoonGameAscii_rom AROM (.clk_i(clk_i), .addr(charAddr_w), .pixel_o(charData_w));
//---------//

// use the scale signal to upsize the text
assign    charRow_w = (py_i - y0) >> (scale_i);
assign    charCol_w = (px_i - x0) >> (scale_i);

// character active    
assign textActive_o = (px_i > x0) && (px_i < x0 + charWidth_i) && (py_i > y0) && (py_i < y0 + charHeight_i) && color_o;

// module outputs only 1 or 0 to indicate active text pixels 
assign color_o = charData_w[charRow_w];
    
assign charAddr_w = charCol_w + charSelect_i*C_W;
    
endmodule
