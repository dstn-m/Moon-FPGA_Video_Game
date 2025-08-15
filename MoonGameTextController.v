`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/03/2025 12:21:52 PM
// Design Name: 
// Module Name: MoonGameTextController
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
`define  A  0
`define  B  1
`define  C  2
`define  D  3
`define  E  4
`define  F  5
`define  G  6
`define  H  7
`define  I  8
`define  J  9
`define  K  10
`define  L  11
`define  M  12
`define  N  13
`define  O  14
`define  P  15
`define  Q  16
`define  R  17
`define  S  18
`define  T  19
`define  U  20
`define  V  21
`define  W  22
`define  X  23
`define  Y  24
`define  Z  25
`define  N0 26
`define  N1 27
`define  N2 28
`define  N3 29
`define  N4 30
`define  N5 31
`define  N6 32
`define  N7 33
`define  N8 34
`define  N9 35
`define  SP 36

module MoonGameTextController #(
                            `include "MoonGameParams.v"
                            )
    (
        input clk_i, rst_i, 
        input [10:0] px_i, py_i,
        input [MG_STATEBITS-1:0] gameState_i,
        output textActive_o,
        output [11:0] color_o

    );   
    
////////////////////////////////////////////
localparam GAP              = 2;
localparam C_H              = 7;
localparam C_W              = 5;
           
localparam startMsgX        = 166;
localparam startMsgY        = 335;
localparam moonTextX        = 300;
localparam moonTextY        = 8;


          
reg [3:0] textScale_r;      
reg [5:0] charSelect_r;   
reg [11:0] textColor;            

reg [10:0] x0 = startMsgX, 
           y0 = startMsgY;
reg [4:0] charCount = 0;

wire [5:0] charHeight_w, charWidth_w, dispWidth_w;  

wire [3:0] textScale_w;

// splash screen message
reg [5:0]   startMsg [21:0];
reg [5:0]   moonText [3:0];

initial begin
    // populate static text messages
    startMsg[0]     = `P;
    startMsg[1]     = `R;
    startMsg[2]     = `E;
    startMsg[3]     = `S;
    startMsg[4]     = `S;
    startMsg[5]     = `SP;
    startMsg[6]     = `A;
    startMsg[7]     = `N;
    startMsg[8]     = `Y;
    startMsg[9]     = `SP;
    startMsg[10]    = `K;
    startMsg[11]    = `E;
    startMsg[12]    = `Y;
    startMsg[13]    = `SP;
    startMsg[14]    = `T;
    startMsg[15]    = `O;
    startMsg[16]    = `SP;
    startMsg[17]    = `S;
    startMsg[18]    = `T;
    startMsg[19]    = `A;
    startMsg[20]    = `R;
    startMsg[21]    = `T;
    
    moonText[0] = `M;
    moonText[1] = `O;
    moonText[2] = `O;
    moonText[3] = `N;
     
end

//--- ASCII DRIVER ---//
AsciiDriver  //#(.SCALE(TEXTSCALE))
            AD (.clk_i(clk_i), .rst_i(rst_i), .px_i(px_i), .py_i(py_i), .x0(x0), .y0(y0), .scale_i(textScale_w), 
            .charWidth_i(charWidth_w), .charHeight_i(charHeight_w), .charSelect_i(charSelect_r), .textActive_o(text_active_w), .color_o(textPixel_w));

always @(posedge clk_i) begin
    //if(rst_i) begin
    //    charCount           <= 0;
    //end
    //else begin
    case(gameState_i)
        MG_SPLASH_SCRN: begin
        
            if (px_i - x0 == charWidth_w) begin     // check value                 
                if(charCount == 21) begin
                    charCount   <= 0;
                    x0          <= startMsgX;
                end
                else begin
                    charCount   <= charCount + 1;
                    x0          <= x0 + dispWidth_w;    // increment x0 with gap for next character
                end
            end        
            
            textScale_r         <= 2; 
            textColor           <= PURPLE;
            charSelect_r        <= startMsg[charCount];
            y0                  <= startMsgY;            
                      
        end 
              
        MG_PLAY_LEVEL: begin
                          
            if (px_i - x0 == charWidth_w) begin     // check value                 
                if(charCount >= 3) begin
                    charCount   <= 0;
                    x0          <= moonTextX;
                end
                else begin
                    charCount   <= charCount + 1;
                    x0          <= x0 + dispWidth_w;    // increment x0 with gap for next character
                end
            end 
            
            y0                  <= moonTextY;
            textScale_r         <= 2; 
            textColor           <= WHITE;      
            charSelect_r        <= moonText[charCount];             
                   
        end
        
        default: begin
            x0                  <= startMsgX;
            y0                  <= 35;
            textScale_r         <= 2; 
            textColor           <= BLACK; 
            charSelect_r        <= `SP;              
        end 
    endcase
    
    if (rst_i) begin
        charCount               <= 0;
        x0                      <= startMsgX;
        y0                      <= startMsgY;
    end    
end 


assign textScale_w  = textScale_r >> 1;                     // if scale == 2, shift = 1

assign charWidth_w  = C_W << textScale_w;                   // if scale == 2, shift 1 := (mult by 2)
assign charHeight_w = C_H << textScale_w;                   // if scale == 2, shift 1 := (mult by 2)

assign dispWidth_w  = charWidth_w + (GAP << textScale_w);   // total x-pixels of character including gap btwn it and the next character

assign textActive_o = text_active_w;                        // text pixels are active
assign color_o      = text_active_w ? textColor : GRN;



endmodule
