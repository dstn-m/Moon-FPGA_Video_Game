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
localparam LINE_HEIGHT      = 16;
           
localparam startMsgX        = 166;
localparam startMsgY        = 335;
localparam moonTextX        = 300;
localparam moonTextY        = 8;


localparam TEXT_IDLE        = 0,
           TEXT_BUSY        = 1,
           TEXT_DONE        = 2;


reg [2:0] draw_states_r = TEXT_IDLE;
          
reg [3:0]   textScale_r;      
reg [5:0]   charSelect_r;   
wire [5:0]  charSelect_w;
reg [11:0]  textColor;            

reg [10:0]  x0 = startMsgX, 
            y0 = startMsgY,            
            x_curr_r;
wire [3:0]  textScale_w;            
reg [7:0]   charCount = 0;
reg [7:0]   textEndIndex_r = 0;
reg [5:0]   msg_select_r = 0;
reg         textStart_r = 0;
reg [7:0]   textStartIndex_r = 0;   
wire [5:0]  charHeight_w, charWidth_w, dispWidth_w;  


// game play messages 
localparam startMsgLen  = 21;
localparam moonMsgLen  = 3;
localparam moonGameTextLen = 99;
localparam gameOverTextLen = 8;

// TEXT ARRAYS //
// splash screen message
reg [5:0]   startMsg    [startMsgLen:0];
reg [5:0]   replayMsg   [22:0];
reg [5:0]   successMsg  [6:0];
reg [5:0]   moonText    [moonMsgLen:0];
reg [5:0]   gameOverMsg [gameOverTextLen:0];
reg [5:0]   moonGameText[moonGameTextLen:0];

// COORDINATE ARRAYS 
reg [10:0]  lineStart_x_r = 16;
reg [10:0]  lineStart_y_r   [29:0];


integer i;
initial begin
    for (i = 0; i < 29 - 1; i = i + 1) begin
        lineStart_y_r[i] = 8 + LINE_HEIGHT * i;
    end      
    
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
    
    replayMsg[0]     = `P;
    replayMsg[1]     = `R;
    replayMsg[2]     = `E;
    replayMsg[3]     = `S;
    replayMsg[4]     = `S;
    replayMsg[5]     = `SP;
    replayMsg[6]     = `A;
    replayMsg[7]     = `N;
    replayMsg[8]     = `Y;
    replayMsg[9]     = `SP;    
    replayMsg[10]    = `K;
    replayMsg[11]    = `E;
    replayMsg[12]    = `Y;
    replayMsg[13]    = `SP;
    replayMsg[14]    = `T;
    replayMsg[15]    = `O;
    replayMsg[16]    = `SP;    
    replayMsg[17]    = `R;
    replayMsg[18]    = `E;
    replayMsg[19]    = `P;
    replayMsg[20]    = `L;
    replayMsg[21]    = `A;    
    replayMsg[22]    = `Y;
    
    moonText[0] = `M;
    moonText[1] = `O;
    moonText[2] = `O;
    moonText[3] = `N;

    gameOverMsg[0]     = `G;
    gameOverMsg[1]     = `A;
    gameOverMsg[2]     = `M;
    gameOverMsg[3]     = `E;
    gameOverMsg[4]     = `SP;
    gameOverMsg[5]     = `O;
    gameOverMsg[6]     = `V;
    gameOverMsg[7]     = `E;
    gameOverMsg[8]     = `R;
    
    moonGameText[0]     = `Y;       
    moonGameText[1]     = `O;   
    moonGameText[2]     = `U;   
    moonGameText[3]     = `SP;  
    moonGameText[4]     = `A;   
    moonGameText[5]     = `R;   
    moonGameText[6]     = `E;   
    moonGameText[7]     = `SP;  
    moonGameText[8]     = `S;   
    moonGameText[9]     = `T;   
    moonGameText[10]    = `R;   
    moonGameText[11]    = `A;   
    moonGameText[12]    = `N;   
    moonGameText[13]    = `D;   
    moonGameText[14]    = `E;   
    moonGameText[15]    = `D;   
    moonGameText[16]    = `SP;  
    moonGameText[17]    = `O;   
    moonGameText[18]    = `N;   
    moonGameText[19]    = `SP; // next  
    moonGameText[20]    = `T;   
    moonGameText[21]    = `H;   
    moonGameText[22]    = `E;   
    moonGameText[23]    = `SP;  
    moonGameText[24]    = `D;   
    moonGameText[25]    = `R;   
    moonGameText[26]    = `E;   
    moonGameText[27]    = `A;   
    moonGameText[28]    = `D;   
    moonGameText[29]    = `E;   
    moonGameText[30]    = `D;   
    moonGameText[31]    = `SP; // next  
    moonGameText[32]    = `M;   
    moonGameText[33]    = `O;   
    moonGameText[34]    = `O;   
    moonGameText[35]    = `N;   
    moonGameText[36]    = `SP; // next 
    moonGameText[37]    = `F;   
    moonGameText[38]    = `I;   
    moonGameText[39]    = `G;   
    moonGameText[40]    = `H;        
    moonGameText[41]    = `T;   
    moonGameText[42]    = `SP;  
    moonGameText[43]    = `T;   
    moonGameText[44]    = `H;   
    moonGameText[45]    = `E;   
    moonGameText[46]    = `SP;  
    moonGameText[47]    = `M;   
    moonGameText[48]    = `O;   
    moonGameText[49]    = `O;        
    moonGameText[50]    = `N;        
    moonGameText[51]    = `B;   
    moonGameText[52]    = `O;   
    moonGameText[53]    = `T;   
    moonGameText[54]    = `S;   
    moonGameText[55]    = `SP;  
    moonGameText[56]    = `A;   
    moonGameText[57]    = `N;   
    moonGameText[58]    = `D;   
    moonGameText[59]    = `SP;  // line 2       
    moonGameText[60]    = `U;        
    moonGameText[61]    = `S;   
    moonGameText[62]    = `E;   
    moonGameText[63]    = `SP;  
    moonGameText[64]    = `T;   
    moonGameText[65]    = `H;   
    moonGameText[66]    = `E;   
    moonGameText[67]    = `I;   
    moonGameText[68]    = `R;   
    moonGameText[69]    = `SP;         
    moonGameText[70]    = `E;        
    moonGameText[71]    = `N;   
    moonGameText[72]    = `E;   
    moonGameText[73]    = `R;   
    moonGameText[74]    = `G;   
    moonGameText[75]    = `Y;   
    moonGameText[76]    = `SP;  
    moonGameText[77]    = `T;   
    moonGameText[78]    = `O;   
    moonGameText[79]    = `SP;  // line 3     
    moonGameText[80]    = `F;        
    moonGameText[81]    = `U;   
    moonGameText[82]    = `E;   
    moonGameText[83]    = `L;   
    moonGameText[84]    = `SP;  
    moonGameText[85]    = `Y;   
    moonGameText[86]    = `O;   
    moonGameText[87]    = `U;   
    moonGameText[88]    = `R;   
    moonGameText[89]    = `SP;         
    moonGameText[90]    = `E;        
    moonGameText[91]    = `S;   
    moonGameText[92]    = `C;   
    moonGameText[93]    = `A;   
    moonGameText[94]    = `P;   
    moonGameText[95]    = `E;   
    moonGameText[96]    = `SP;  
    moonGameText[97]    = `P;   
    moonGameText[98]    = `O;   
    moonGameText[99]    = `D;   // line 4     
    
    successMsg[0]     = `S;
    successMsg[1]     = `U;
    successMsg[2]     = `C;
    successMsg[3]     = `C;
    successMsg[4]     = `E;
    successMsg[5]     = `S;
    successMsg[6]     = `S;
  
end    
//--- ASCII DRIVER ---//
AsciiDriver  //#(.SCALE(TEXTSCALE))
            AD (.clk_i(clk_i), .px_i(px_i), .py_i(py_i), .x0(x_curr_r), .y0(y0), .scale_i(textScale_w), 
            .charWidth_i(charWidth_w), .charHeight_i(charHeight_w), .charSelect_i(charSelect_w), .textActive_o(text_active_w), .color_o(textPixel_w));

reg [1:0] clk_counter_r = 0;
always @(posedge clk_i) begin
    if (rst_i) begin
        textStart_r     <= 0;
        textEndIndex_r     <= 0;
        x0              <= startMsgX;
        y0              <= startMsgY;
        clk_counter_r   <= 0;
        textColor       <= BLACK; 
        textScale_r     <= 2; 
        charSelect_r    <= `SP;    
        textStartIndex_r<= 0;  
        msg_select_r    <= 0;        


    end
    else begin
        textStart_r     <= 0;
        clk_counter_r   <= clk_counter_r + 1;
        //if (clk_counter_r == 3) begin 
            case(gameState_i)
                MG_SPLASH_SCRN: begin
                    if(px_i == startMsgX && py_i == startMsgY) begin 
                        textStart_r     <= 1;    
                        msg_select_r    <= 0;
                    end 
                    textStartIndex_r<= 0;   
                    x0              <= startMsgX;
                    y0              <= startMsgY; 
                    textScale_r     <= 2; 
                    textColor       <= PURPLE;
                    textEndIndex_r     <= startMsgLen;
                    //if (px_i - x0 == charWidth_w) begin     // check value                 
                    //    if(charCount == 21) begin
                    //   //     charCount   <= 0;
                    //        x0          <= startMsgX;
                    //    end
                    //    else begin
                    //        charCount   <= charCount + 1;
                    //        x0          <= x0 + dispWidth_w;    // increment x0 with gap for next character
                    //    end
                    //end        
                    

                   // charSelect_r        <= startMsg[charCount];
                               
                            
                end 
                MG_MSG_SCRN: begin
                    // set up chars to display depending on line 
                    // assign text properties, similar to a function call 
                    // include start index and # chars to display on the current line 
                    if(px_i == startMsgX && py_i == lineStart_y_r[12]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 0;   
                        msg_select_r    <= 1;
                        x0              <= startMsgX;
                        y0              <= lineStart_y_r[12]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 19;                        
                                            
                    end 
                    else if(px_i == (startMsgX + 16*4) && py_i == lineStart_y_r[13]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 20;//textStartIndex_r + textEndIndex_r + 1 ;
                        msg_select_r    <= 1;
                        x0              <= (startMsgX + 16*4);
                        y0              <= lineStart_y_r[13]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 31;                        
                                            
                    end 
                    else if(px_i == (startMsgX + 16*7) && py_i == lineStart_y_r[14]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 32;//textStartIndex_r + textEndIndex_r + 1 ;   
                        msg_select_r    <= 1;
                        x0              <= (startMsgX + 16*7);
                        y0              <= lineStart_y_r[14]; 
                        textScale_r     <= 2; 
                        textColor       <= RED;
                        textEndIndex_r     <= 36;                        
                                            
                    end 
                    else if(px_i == startMsgX-16 && py_i == lineStart_y_r[15]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 37;//textStartIndex_r + textEndIndex_r + 1 ;   
                        msg_select_r    <= 1;
                        x0              <= startMsgX-16;
                        y0              <= lineStart_y_r[15]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 59;                        
                                            
                    end
                    else if(px_i == startMsgX && py_i == lineStart_y_r[16]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 60;//textStartIndex_r + textEndIndex_r + 1 ;   
                        msg_select_r    <= 1;
                        x0              <= startMsgX;
                        y0              <= lineStart_y_r[16]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 79;                        
                                            
                    end    
                    else if(px_i == startMsgX && py_i == lineStart_y_r[17]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 80;//textStartIndex_r + textEndIndex_r + 1 ;   
                        msg_select_r    <= 1;
                        x0              <= startMsgX;
                        y0              <= lineStart_y_r[17]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 99;                        
                                            
                    end
                    else if(px_i == startMsgX && py_i == startMsgY) begin 
                        textStart_r     <= 1;  
                        textStartIndex_r<= 0;
                        msg_select_r    <= 0;  
                        x0              <= startMsgX;
                        y0              <= startMsgY; 
                        textScale_r     <= 2; 
                        textColor       <= PURPLE;
                        textEndIndex_r     <= startMsgLen;                       
                                            
                    end 
                    else begin
                        textStartIndex_r<= textStartIndex_r;//textStartIndex_r + textEndIndex_r + 1 ;   
                        msg_select_r    <= msg_select_r;
                        x0              <= x0;
                        y0              <= y0;
                        textScale_r     <= textScale_r; 
                        textColor       <= textColor;
                        textEndIndex_r     <= textEndIndex_r;                      
                    
                    
                    end 
                  
                    
                end 
                
                MG_PLAY_LEVEL: begin
                    if(px_i == moonTextX && py_i == moonTextY) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 0;   
                        msg_select_r    <= 2;
                        x0              <= moonTextX;
                        y0              <= moonTextY; 
                        textScale_r     <= 2; 
                        textColor       <= RED;
                        textEndIndex_r     <= moonMsgLen;                        
                                            
                    end                                 
                    //if (px_i - x0 == charWidth_w) begin     // check value                 
                    //    if(charCount >= 3) begin
                    //        //charCount   <= 0;
                    //        x0          <= moonTextX;
                    //    end
                    //    else begin
                    //        //charCount   <= charCount + 1;
                    //        x0          <= x0 + dispWidth_w;    // increment x0 with gap for next character
                    //    end
                    //end 
                    //
                    //y0                  <= moonTextY;
                    //textScale_r         <= 2; 
                    //textColor           <= RED;      
                    ////charSelect_r        <= moonText[charCount];             
                        
                end
                MG_PLAYERWIN: begin
                    if(px_i == 224 && py_i == lineStart_y_r[1]) begin 
                        textStart_r     <= 1;    
                        textStartIndex_r<= 0;
                        msg_select_r    <= 5;  
                        x0              <= 224;
                        y0              <= lineStart_y_r[1]; 
                        textScale_r     <= 4; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 6;                       
                                            
                    end                 
                    else if(px_i == startMsgX-16 && py_i == startMsgY + 16 * 3) begin 
                        textStart_r     <= 1;    
                        textStartIndex_r<= 0;
                        msg_select_r    <= 4;  
                        x0              <= startMsgX-16;
                        y0              <= startMsgY + 16 * 3; 
                        textScale_r     <= 2; 
                        textColor       <= BLACK;
                        textEndIndex_r     <= 22;                       
                                            
                    end                 
                end 
                MG_GAMEOVER : begin 
                    if(px_i == 192 && py_i == lineStart_y_r[17]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 0;   
                        msg_select_r    <= 3;
                        x0              <= 192;
                        y0              <= lineStart_y_r[17]; 
                        textScale_r     <= 4; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= gameOverTextLen;                        
                                            
                    end   
                    else if(px_i == startMsgX-16 && py_i == startMsgY) begin 
                        textStart_r     <= 1;    
                        textStartIndex_r<= 0;
                        msg_select_r    <= 4;  
                        x0              <= startMsgX-16;
                        y0              <= startMsgY; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 22;                       
                                            
                    end                     
                end 
                default: begin
                    x0                  <= startMsgX;
                    y0                  <= 35;
                    textScale_r         <= 2; 
                    textColor           <= BLACK; 
                    //charSelect_r        <= `SP;              
                end 
            endcase
        //end     
    end
    
end 
/*
always @(posedge clk_i) begin
    if (rst_i) begin
        charCount       <= 0;
        x0              <= startMsgX;
        y0              <= startMsgY;
        clk_counter_r   <= 0;
        textColor       <= BLACK; 
        textScale_r     <= 2; 
        charSelect_r    <= `SP;      
    end
    else begin
        clk_counter_r <= clk_counter_r + 1;
        if (clk_counter_r == 3) begin 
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
                    textColor           <= RED;      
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
        end     
    end
    
end 
*/
always @(posedge clk_i) begin
    if (rst_i) begin
        draw_states_r   <= TEXT_IDLE;        
        charCount       <= 0;
        x_curr_r        <= 0;
    end 
    else begin 
        case(draw_states_r) 
            TEXT_IDLE : begin 
                if(textStart_r) begin 
                    draw_states_r <= TEXT_BUSY;
                    x_curr_r      <= x0;
                    charCount     <= textStartIndex_r;
                end 
                else begin 
                    draw_states_r <= TEXT_IDLE;
                end 
            end 
            TEXT_BUSY : begin 
                if(py_i == y0 + charHeight_w) begin 
                    draw_states_r <= TEXT_DONE;
                end 
                else begin 
                    draw_states_r <= TEXT_BUSY;
                    if (px_i - x_curr_r == charWidth_w) begin       // end of character reached                 
                        if(charCount == textEndIndex_r) begin           // current pixel row complete
                            charCount         <= textStartIndex_r;      // reset index for next pixel row 
                            x_curr_r          <= x0;                    // reset x pixel 
                        end
                        else begin
                            charCount   <= charCount + 1;            // go to next character 
                            x_curr_r    <= x_curr_r + dispWidth_w;   // increment x0 with gap for next character
                        end
                    end   
                end 
            end 
            TEXT_DONE : begin 
                draw_states_r <= TEXT_IDLE;
            end     
            default : begin 
                draw_states_r   <= TEXT_IDLE; 
                charCount       <= 0;
                x_curr_r        <= 0;           
            end 
        endcase 
    end 
end     

assign charSelect_w = (msg_select_r == 0) ? startMsg    [ charCount ] :
                      (msg_select_r == 1) ? moonGameText[ charCount ] :  
                      (msg_select_r == 2) ? moonText    [ charCount ] :  
                      (msg_select_r == 3) ? gameOverMsg [ charCount ] :  
                      (msg_select_r == 4) ? replayMsg   [ charCount ] : 
                      (msg_select_r == 5) ? successMsg  [ charCount ] : `SP;

assign textScale_w  = textScale_r >> 1;                     // if scale == 2, shift = 1

assign charWidth_w  = C_W << textScale_w;                   // if scale == 2, shift 1 := (mult by 2)
assign charHeight_w = C_H << textScale_w;                   // if scale == 2, shift 1 := (mult by 2)

assign dispWidth_w  = charWidth_w + (GAP << textScale_w);   // total x-pixels of character including gap btwn it and the next character

assign textActive_o = text_active_w;                        // text pixels are active
assign color_o      = text_active_w ? textColor : GRN;



endmodule
