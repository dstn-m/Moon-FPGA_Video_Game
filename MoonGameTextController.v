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
        input clk_i, rst_i, difficulty_sel_i,
        input [10:0] px_i, py_i,
        input [MG_STATEBITS-1:0] gameState_i,
        input [2:0] map_select_i,
        output textActive_o,
        output [11:0] color_o

    );   
    
////////////////////////////////////////////
localparam GAP              = 2;
localparam C_H              = 7;
localparam C_W              = 5;
localparam LINE_HEIGHT      = 16;
          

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
localparam ANY_KEY_START_TXTLen  = 21;
localparam moonMsgLen  = 3;
localparam MOON_GAME_TXTLen = 99;
localparam gameOverTextLen = 8;

// TEXT ARRAYS //
// splash screen message
reg [5:0]   ANY_KEY_START_TXT    [ANY_KEY_START_TXTLen:0];
reg [5:0]   ANY_KEY_REPLAY_TXT   [22:0];
reg [5:0]   SUCCESS_TXT  [6:0];
reg [5:0]   MOON_TXT    [moonMsgLen:0];
reg [5:0]   GAME_OVER_TXT [gameOverTextLen:0];
reg [5:0]   MOON_GAME_TXT[MOON_GAME_TXTLen:0];
reg [5:0]   LEVEL_123_TXT    [5:0];
reg [5:0]   LEVEL_123_TXTDisp[6:0];
wire [5:0]  LEVEL_NUM_TXT [1:0];
reg [5:0]   FWD_LEVEL_RETRY_TXT [23:0];
reg [5:0]   GAME_RESTART_TXT [25:0];
reg [5:0]   DIFFICULTY_TXT [36:0];
reg [5:0]   FIRE_START_TXT [18:0];
reg [5:0]   ESCAPE_TXT [15:0];

// COORDINATE ARRAYS 
reg [10:0]  lineStart_x_r = 16;
reg [10:0]  lineStart_y_r   [29:0];


localparam ANY_KEY_START_SEL    = 0,
           MOON_GAME_SEL        = 1,
           MOON_SEL             = 2,
           GAME_OVER_SEL        = 3,
           ANY_KEY_REPLAY_SEL   = 4,
           SUCCESS_SEL          = 5,
           LEVEL_123_SEL        = 6,
           LEVEL_NUM_SEL        = 7,
           FWD_LEVEL_RETRY_SEL  = 8,
           GAME_RESTART_SEL     = 9,
           DIFFICULTY_SEL       = 10,
           FIRE_START_SEL       = 11,
           ESCAPE_SEL           = 12;

integer i;
initial begin
    for (i = 0; i < 29 - 1; i = i + 1) begin
        lineStart_y_r[i] = 8 + LINE_HEIGHT * i;
    end      
    
    // populate static text messages
    ANY_KEY_START_TXT[0]     = `P;
    ANY_KEY_START_TXT[1]     = `R;
    ANY_KEY_START_TXT[2]     = `E;
    ANY_KEY_START_TXT[3]     = `S;
    ANY_KEY_START_TXT[4]     = `S;
    ANY_KEY_START_TXT[5]     = `SP;
    ANY_KEY_START_TXT[6]     = `A;
    ANY_KEY_START_TXT[7]     = `N;
    ANY_KEY_START_TXT[8]     = `Y;
    ANY_KEY_START_TXT[9]     = `SP;    
    ANY_KEY_START_TXT[10]    = `K;
    ANY_KEY_START_TXT[11]    = `E;
    ANY_KEY_START_TXT[12]    = `Y;
    ANY_KEY_START_TXT[13]    = `SP;
    ANY_KEY_START_TXT[14]    = `T;
    ANY_KEY_START_TXT[15]    = `O;
    ANY_KEY_START_TXT[16]    = `SP;
    ANY_KEY_START_TXT[17]    = `S;
    ANY_KEY_START_TXT[18]    = `T;
    ANY_KEY_START_TXT[19]    = `A;
    ANY_KEY_START_TXT[20]    = `R;
    ANY_KEY_START_TXT[21]    = `T;
    
    ANY_KEY_REPLAY_TXT[0]     = `P;
    ANY_KEY_REPLAY_TXT[1]     = `R;
    ANY_KEY_REPLAY_TXT[2]     = `E;
    ANY_KEY_REPLAY_TXT[3]     = `S;
    ANY_KEY_REPLAY_TXT[4]     = `S;
    ANY_KEY_REPLAY_TXT[5]     = `SP;
    ANY_KEY_REPLAY_TXT[6]     = `A;
    ANY_KEY_REPLAY_TXT[7]     = `N;
    ANY_KEY_REPLAY_TXT[8]     = `Y;
    ANY_KEY_REPLAY_TXT[9]     = `SP;    
    ANY_KEY_REPLAY_TXT[10]    = `K;
    ANY_KEY_REPLAY_TXT[11]    = `E;
    ANY_KEY_REPLAY_TXT[12]    = `Y;
    ANY_KEY_REPLAY_TXT[13]    = `SP;
    ANY_KEY_REPLAY_TXT[14]    = `T;
    ANY_KEY_REPLAY_TXT[15]    = `O;
    ANY_KEY_REPLAY_TXT[16]    = `SP;    
    ANY_KEY_REPLAY_TXT[17]    = `R;
    ANY_KEY_REPLAY_TXT[18]    = `E;
    ANY_KEY_REPLAY_TXT[19]    = `P;
    ANY_KEY_REPLAY_TXT[20]    = `L;
    ANY_KEY_REPLAY_TXT[21]    = `A;    
    ANY_KEY_REPLAY_TXT[22]    = `Y;
    
    MOON_TXT[0] = `M;
    MOON_TXT[1] = `O;
    MOON_TXT[2] = `O;
    MOON_TXT[3] = `N;

    GAME_OVER_TXT[0]     = `G;
    GAME_OVER_TXT[1]     = `A;
    GAME_OVER_TXT[2]     = `M;
    GAME_OVER_TXT[3]     = `E;
    GAME_OVER_TXT[4]     = `SP;
    GAME_OVER_TXT[5]     = `O;
    GAME_OVER_TXT[6]     = `V;
    GAME_OVER_TXT[7]     = `E;
    GAME_OVER_TXT[8]     = `R;
    
    MOON_GAME_TXT[0]     = `Y;       
    MOON_GAME_TXT[1]     = `O;   
    MOON_GAME_TXT[2]     = `U;   
    MOON_GAME_TXT[3]     = `SP;  
    MOON_GAME_TXT[4]     = `A;   
    MOON_GAME_TXT[5]     = `R;   
    MOON_GAME_TXT[6]     = `E;   
    MOON_GAME_TXT[7]     = `SP;  
    MOON_GAME_TXT[8]     = `S;   
    MOON_GAME_TXT[9]     = `T;   
    MOON_GAME_TXT[10]    = `R;   
    MOON_GAME_TXT[11]    = `A;   
    MOON_GAME_TXT[12]    = `N;   
    MOON_GAME_TXT[13]    = `D;   
    MOON_GAME_TXT[14]    = `E;   
    MOON_GAME_TXT[15]    = `D;   
    MOON_GAME_TXT[16]    = `SP;  
    MOON_GAME_TXT[17]    = `O;   
    MOON_GAME_TXT[18]    = `N;   
    MOON_GAME_TXT[19]    = `SP; // next  
    MOON_GAME_TXT[20]    = `T;   
    MOON_GAME_TXT[21]    = `H;   
    MOON_GAME_TXT[22]    = `E;   
    MOON_GAME_TXT[23]    = `SP;  
    MOON_GAME_TXT[24]    = `D;   
    MOON_GAME_TXT[25]    = `R;   
    MOON_GAME_TXT[26]    = `E;   
    MOON_GAME_TXT[27]    = `A;   
    MOON_GAME_TXT[28]    = `D;   
    MOON_GAME_TXT[29]    = `E;   
    MOON_GAME_TXT[30]    = `D;   
    MOON_GAME_TXT[31]    = `SP; // next  
    MOON_GAME_TXT[32]    = `M;   
    MOON_GAME_TXT[33]    = `O;   
    MOON_GAME_TXT[34]    = `O;   
    MOON_GAME_TXT[35]    = `N;   
    MOON_GAME_TXT[36]    = `SP; // next 
    MOON_GAME_TXT[37]    = `F;   
    MOON_GAME_TXT[38]    = `I;   
    MOON_GAME_TXT[39]    = `G;   
    MOON_GAME_TXT[40]    = `H;        
    MOON_GAME_TXT[41]    = `T;   
    MOON_GAME_TXT[42]    = `SP;  
    MOON_GAME_TXT[43]    = `T;   
    MOON_GAME_TXT[44]    = `H;   
    MOON_GAME_TXT[45]    = `E;   
    MOON_GAME_TXT[46]    = `SP;  
    MOON_GAME_TXT[47]    = `M;   
    MOON_GAME_TXT[48]    = `O;   
    MOON_GAME_TXT[49]    = `O;        
    MOON_GAME_TXT[50]    = `N;        
    MOON_GAME_TXT[51]    = `B;   
    MOON_GAME_TXT[52]    = `O;   
    MOON_GAME_TXT[53]    = `T;   
    MOON_GAME_TXT[54]    = `S;   
    MOON_GAME_TXT[55]    = `SP;  
    MOON_GAME_TXT[56]    = `A;   
    MOON_GAME_TXT[57]    = `N;   
    MOON_GAME_TXT[58]    = `D;   
    MOON_GAME_TXT[59]    = `SP;  // line 2       
    MOON_GAME_TXT[60]    = `U;        
    MOON_GAME_TXT[61]    = `S;   
    MOON_GAME_TXT[62]    = `E;   
    MOON_GAME_TXT[63]    = `SP;  
    MOON_GAME_TXT[64]    = `T;   
    MOON_GAME_TXT[65]    = `H;   
    MOON_GAME_TXT[66]    = `E;   
    MOON_GAME_TXT[67]    = `I;   
    MOON_GAME_TXT[68]    = `R;   
    MOON_GAME_TXT[69]    = `SP;         
    MOON_GAME_TXT[70]    = `E;        
    MOON_GAME_TXT[71]    = `N;   
    MOON_GAME_TXT[72]    = `E;   
    MOON_GAME_TXT[73]    = `R;   
    MOON_GAME_TXT[74]    = `G;   
    MOON_GAME_TXT[75]    = `Y;   
    MOON_GAME_TXT[76]    = `SP;  
    MOON_GAME_TXT[77]    = `T;   
    MOON_GAME_TXT[78]    = `O;   
    MOON_GAME_TXT[79]    = `SP;  // line 3     
    MOON_GAME_TXT[80]    = `F;        
    MOON_GAME_TXT[81]    = `U;   
    MOON_GAME_TXT[82]    = `E;   
    MOON_GAME_TXT[83]    = `L;   
    MOON_GAME_TXT[84]    = `SP;  
    MOON_GAME_TXT[85]    = `Y;   
    MOON_GAME_TXT[86]    = `O;   
    MOON_GAME_TXT[87]    = `U;   
    MOON_GAME_TXT[88]    = `R;   
    MOON_GAME_TXT[89]    = `SP;         
    MOON_GAME_TXT[90]    = `E;        
    MOON_GAME_TXT[91]    = `S;   
    MOON_GAME_TXT[92]    = `C;   
    MOON_GAME_TXT[93]    = `A;   
    MOON_GAME_TXT[94]    = `P;   
    MOON_GAME_TXT[95]    = `E;   
    MOON_GAME_TXT[96]    = `SP;  
    MOON_GAME_TXT[97]    = `P;   
    MOON_GAME_TXT[98]    = `O;   
    MOON_GAME_TXT[99]    = `D;   // line 4     
    
    SUCCESS_TXT[0]     = `S;
    SUCCESS_TXT[1]     = `U;
    SUCCESS_TXT[2]     = `C;
    SUCCESS_TXT[3]     = `C;
    SUCCESS_TXT[4]     = `E;
    SUCCESS_TXT[5]     = `S;
    SUCCESS_TXT[6]     = `S;

    LEVEL_123_TXT[0]     = `L;       
    LEVEL_123_TXT[1]     = `E;   
    LEVEL_123_TXT[2]     = `V;   
    LEVEL_123_TXT[3]     = `E;  
    LEVEL_123_TXT[4]     = `L;   
    LEVEL_123_TXT[5]     = `SP;   
    //LEVEL_123_TXT[6]     = `N1;   
    //LEVEL_123_TXT[7]     = `N2;  
    //LEVEL_123_TXT[8]     = `N3;     
    FWD_LEVEL_RETRY_TXT[0]     = `P;
    FWD_LEVEL_RETRY_TXT[1]     = `R;
    FWD_LEVEL_RETRY_TXT[2]     = `E;
    FWD_LEVEL_RETRY_TXT[3]     = `S;
    FWD_LEVEL_RETRY_TXT[4]     = `S;
    FWD_LEVEL_RETRY_TXT[5]     = `SP;
    FWD_LEVEL_RETRY_TXT[6]     = `F;
    FWD_LEVEL_RETRY_TXT[7]     = `W;
    FWD_LEVEL_RETRY_TXT[8]     = `D;
    FWD_LEVEL_RETRY_TXT[9]     = `SP;    
    FWD_LEVEL_RETRY_TXT[10]    = `T;
    FWD_LEVEL_RETRY_TXT[11]    = `O;
    FWD_LEVEL_RETRY_TXT[12]    = `SP;
    FWD_LEVEL_RETRY_TXT[13]    = `R;
    FWD_LEVEL_RETRY_TXT[14]    = `E;
    FWD_LEVEL_RETRY_TXT[15]    = `T;
    FWD_LEVEL_RETRY_TXT[16]    = `R;    
    FWD_LEVEL_RETRY_TXT[17]    = `Y;
    FWD_LEVEL_RETRY_TXT[18]    = `SP;
    FWD_LEVEL_RETRY_TXT[19]    = `L;
    FWD_LEVEL_RETRY_TXT[20]    = `E;
    FWD_LEVEL_RETRY_TXT[21]    = `V;    
    FWD_LEVEL_RETRY_TXT[22]    = `E;    
    FWD_LEVEL_RETRY_TXT[23]    = `L;    

    GAME_RESTART_TXT[0]     = `P;
    GAME_RESTART_TXT[1]     = `R;
    GAME_RESTART_TXT[2]     = `E;
    GAME_RESTART_TXT[3]     = `S;
    GAME_RESTART_TXT[4]     = `S;
    GAME_RESTART_TXT[5]     = `SP;
    GAME_RESTART_TXT[6]     = `B;
    GAME_RESTART_TXT[7]     = `A;
    GAME_RESTART_TXT[8]     = `C;
    GAME_RESTART_TXT[9]     = `K;
    GAME_RESTART_TXT[10]    = `SP;    
    GAME_RESTART_TXT[11]    = `T;
    GAME_RESTART_TXT[12]    = `O;
    GAME_RESTART_TXT[13]    = `SP;
    GAME_RESTART_TXT[14]    = `R;
    GAME_RESTART_TXT[15]    = `E;
    GAME_RESTART_TXT[16]    = `S;
    GAME_RESTART_TXT[17]    = `T;    
    GAME_RESTART_TXT[18]    = `A;
    GAME_RESTART_TXT[19]    = `R;
    GAME_RESTART_TXT[20]    = `T;
    GAME_RESTART_TXT[21]    = `SP;
    GAME_RESTART_TXT[22]    = `G;    
    GAME_RESTART_TXT[23]    = `A;    
    GAME_RESTART_TXT[24]    = `M; 
    GAME_RESTART_TXT[25]    = `E;
    
    DIFFICULTY_TXT[0]     = `P;
    DIFFICULTY_TXT[1]     = `R;
    DIFFICULTY_TXT[2]     = `E;
    DIFFICULTY_TXT[3]     = `S;
    DIFFICULTY_TXT[4]     = `S;
    DIFFICULTY_TXT[5]     = `SP;
    DIFFICULTY_TXT[6]     = `J;
    DIFFICULTY_TXT[7]     = `U;
    DIFFICULTY_TXT[8]     = `M;
    DIFFICULTY_TXT[9]     = `P;    
    DIFFICULTY_TXT[10]    = `SP;
    DIFFICULTY_TXT[11]    = `T;
    DIFFICULTY_TXT[12]    = `O;
    DIFFICULTY_TXT[13]    = `SP;
    DIFFICULTY_TXT[14]    = `S;
    DIFFICULTY_TXT[15]    = `E;
    DIFFICULTY_TXT[16]    = `L;    
    DIFFICULTY_TXT[17]    = `E;
    DIFFICULTY_TXT[18]    = `C;
    DIFFICULTY_TXT[19]    = `T;
    DIFFICULTY_TXT[20]    = `SP;
    DIFFICULTY_TXT[21]    = `D;    
    DIFFICULTY_TXT[22]    = `I;
    DIFFICULTY_TXT[23]    = `F;  
    DIFFICULTY_TXT[24]    = `F;   
    DIFFICULTY_TXT[25]    = `I;   
    DIFFICULTY_TXT[26]    = `C;   
    DIFFICULTY_TXT[27]    = `U;   
    DIFFICULTY_TXT[28]    = `L;   
    DIFFICULTY_TXT[29]    = `T;   
    DIFFICULTY_TXT[30]    = `Y;   
    DIFFICULTY_TXT[31]    = `SP; // 0-31 
    DIFFICULTY_TXT[32]    = `E;  // EASY = 32-35 
    DIFFICULTY_TXT[33]    = `A;   
    DIFFICULTY_TXT[34]    = `S;   
    DIFFICULTY_TXT[35]    = `Y;   
    DIFFICULTY_TXT[36]    = `H;  // HARD = 36-39   
    DIFFICULTY_TXT[37]    = `A;   
    DIFFICULTY_TXT[38]    = `R;   
    DIFFICULTY_TXT[39]    = `D;  

    FIRE_START_TXT[0]     = `P;
    FIRE_START_TXT[1]     = `R;
    FIRE_START_TXT[2]     = `E;
    FIRE_START_TXT[3]     = `S;
    FIRE_START_TXT[4]     = `S;
    FIRE_START_TXT[5]     = `SP;
    FIRE_START_TXT[6]     = `F;
    FIRE_START_TXT[7]     = `I;
    FIRE_START_TXT[8]     = `R;
    FIRE_START_TXT[9]     = `E;
    FIRE_START_TXT[10]    = `SP;    
    FIRE_START_TXT[11]    = `T;
    FIRE_START_TXT[12]    = `O;
    FIRE_START_TXT[13]    = `SP;
    FIRE_START_TXT[14]    = `S;
    FIRE_START_TXT[15]    = `T;
    FIRE_START_TXT[16]    = `A;
    FIRE_START_TXT[17]    = `R;    
    FIRE_START_TXT[18]    = `T;

    ESCAPE_TXT[0]     = `Y;
    ESCAPE_TXT[1]     = `O;
    ESCAPE_TXT[2]     = `U;
    ESCAPE_TXT[3]     = `SP;
    ESCAPE_TXT[4]     = `E;
    ESCAPE_TXT[5]     = `S;
    ESCAPE_TXT[6]     = `C;
    ESCAPE_TXT[7]     = `A;
    ESCAPE_TXT[8]     = `P;
    ESCAPE_TXT[9]     = `E;
    ESCAPE_TXT[10]    = `D;    
    ESCAPE_TXT[11]    = `SP;
    ESCAPE_TXT[12]    = `F;
    ESCAPE_TXT[13]    = `R;
    ESCAPE_TXT[14]    = `O;
    ESCAPE_TXT[15]    = `M;
  
end    
//--- ASCII DRIVER ---//
AsciiDriver  //#(.SCALE(TEXTSCALE))
            AD (.clk_i(clk_i), .px_i(px_i), .py_i(py_i), .x0(x_curr_r), .y0(y0), .scale_i(textScale_w), 
            .charWidth_i(charWidth_w), .charHeight_i(charHeight_w), .charSelect_i(charSelect_w), .textActive_o(text_active_w), .color_o(textPixel_w));

reg [1:0] clk_counter_r = 0;

assign LEVEL_NUM_TXT[0] = (map_select_i == 0) ? `N1 :
                          (map_select_i == 1) ? `N2 : `N3;
assign LEVEL_NUM_TXT[1] = `SP;                          
                    

always @(posedge clk_i) begin
    if (rst_i) begin
        textStart_r     <= 0;
        textEndIndex_r     <= 0;
        x0              <= moonTextX;
        y0              <= moonTextY;
        clk_counter_r   <= 0;
        textColor       <= BLACK; 
        textScale_r     <= 2; 
        charSelect_r    <= `SP;    
        textStartIndex_r<= 0;  
        msg_select_r    <= ANY_KEY_START_SEL;        


    end
    else begin
        textStart_r         <= 0;
        clk_counter_r       <= clk_counter_r + 1;
        
        //if (clk_counter_r == 3) begin 
            case(gameState_i)
                // set up chars to display depending on line for each state  
                // assign text properties, similar to a function call 
                // include start index and # chars to display on the current line
                MG_SPLASH_SCRN: begin
                    if(px_i == startMsgX && py_i == startMsgY) begin 
                        textStart_r     <= 1;    
                        msg_select_r    <= ANY_KEY_START_SEL;
                    end 
                    textStartIndex_r<= 0;   
                    x0              <= startMsgX;
                    y0              <= startMsgY; 
                    textScale_r     <= 2; 
                    textColor       <= PURPLE;
                    textEndIndex_r     <= ANY_KEY_START_TXTLen;
                               
                            
                end 
                MG_MSG_SCRN: begin 
                    if(px_i == startMsgX && py_i == lineStart_y_r[12]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 0;   
                        msg_select_r    <= MOON_GAME_SEL;
                        x0              <= startMsgX;
                        y0              <= lineStart_y_r[12]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 19;                        
                                            
                    end 
                    else if(px_i == (startMsgX + 16*4) && py_i == lineStart_y_r[13]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 20;//textStartIndex_r + textEndIndex_r + 1 ;
                        msg_select_r    <= MOON_GAME_SEL;
                        x0              <= (startMsgX + 16*4);
                        y0              <= lineStart_y_r[13]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 31;                        
                                            
                    end 
                    else if(px_i == (startMsgX + 16*7) && py_i == lineStart_y_r[14]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 32;//textStartIndex_r + textEndIndex_r + 1 ;   
                        msg_select_r    <= MOON_GAME_SEL;
                        x0              <= (startMsgX + 16*7);
                        y0              <= lineStart_y_r[14]; 
                        textScale_r     <= 2; 
                        textColor       <= RED;
                        textEndIndex_r     <= 36;                        
                                            
                    end 
                    else if(px_i == startMsgX-16 && py_i == lineStart_y_r[15]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 37;//textStartIndex_r + textEndIndex_r + 1 ;   
                        msg_select_r    <= MOON_GAME_SEL;
                        x0              <= startMsgX-16;
                        y0              <= lineStart_y_r[15]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 59;                        
                                            
                    end
                    else if(px_i == startMsgX && py_i == lineStart_y_r[16]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 60;//textStartIndex_r + textEndIndex_r + 1 ;   
                        msg_select_r    <= MOON_GAME_SEL;
                        x0              <= startMsgX;
                        y0              <= lineStart_y_r[16]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 79;                        
                                            
                    end    
                    else if(px_i == startMsgX && py_i == lineStart_y_r[17]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 80;//textStartIndex_r + textEndIndex_r + 1 ;   
                        msg_select_r    <= MOON_GAME_SEL;
                        x0              <= startMsgX;
                        y0              <= lineStart_y_r[17]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 99;                        
                                            
                    end
                    else if(px_i == startMsgX-16*4 && py_i == lineStart_y_r[20]) begin 
                        textStart_r     <= 1;  
                        textStartIndex_r<= 0;
                        msg_select_r    <= DIFFICULTY_SEL;  
                        x0              <= startMsgX-16*4;
                        y0              <= lineStart_y_r[20]; 
                        textScale_r     <= 2; 
                        textColor       <= PURPLE;
                        textEndIndex_r     <= 31;                       
                                            
                    end                    
                    else if(px_i == startMsgX+16*7 && py_i == lineStart_y_r[21]) begin 
                        textStart_r     <= 1;  
                        textStartIndex_r<= (difficulty_sel_i == DIFF_EASY) ? 32 : 36;
                        msg_select_r    <= DIFFICULTY_SEL;  
                        x0              <= startMsgX+16*7;
                        y0              <= lineStart_y_r[21]; 
                        textScale_r     <= 2; 
                        textColor       <= (difficulty_sel_i == DIFF_EASY) ? WHITE : RED;
                        textEndIndex_r  <= (difficulty_sel_i == DIFF_EASY) ? 35 : 39;                       
                                            
                    end
                    else if(px_i == startMsgX+32 && py_i == lineStart_y_r[23]) begin 
                        textStart_r     <= 1;  
                        textStartIndex_r<= 0;
                        msg_select_r    <= FIRE_START_SEL;  
                        x0              <= startMsgX+32;
                        y0              <= lineStart_y_r[23]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r  <= 18;                       
                                            
                    end
                    //else if(px_i == startMsgX && py_i == startMsgY) begin 
                    //    textStart_r     <= 1;  
                    //    textStartIndex_r<= 0;
                    //    msg_select_r    <= ANY_KEY_START_SEL;  
                    //    x0              <= startMsgX;
                    //    y0              <= startMsgY; 
                    //    textScale_r     <= 2; 
                    //    textColor       <= PURPLE;
                    //    textEndIndex_r     <= ANY_KEY_START_TXTLen;                       
                    //                        
                    //end 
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
                MG_LEVEL_TEXT : begin 
                    // LEVEL 1,2,3
                    if(px_i == 192 && py_i == lineStart_y_r[17]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 0;   
                        msg_select_r    <= LEVEL_123_SEL;
                        x0              <= 192;
                        y0              <= lineStart_y_r[17]; 
                        textScale_r     <= 4; 
                        textColor       <= LIGHT_GRN;
                        textEndIndex_r     <= 4;                        
                                            
                    end               
                    else if(px_i == 192 + 58 && py_i == lineStart_y_r[20]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 0;   
                        msg_select_r    <= LEVEL_NUM_SEL;
                        x0              <= 192 + 58;
                        y0              <= lineStart_y_r[20]; 
                        textScale_r     <= 4; 
                        textColor       <= LIGHT_GRN;
                        textEndIndex_r  <= 1;                        
                                            
                    end                
                end 
                
                MG_PLAY_LEVEL: begin    
                    // 'MOON'
                    if(px_i == moonTextX && py_i == moonTextY) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 0;   
                        msg_select_r    <= MOON_SEL;
                        x0              <= moonTextX;
                        y0              <= moonTextY; 
                        textScale_r     <= 2; 
                        textColor       <= LIGHT_RED;
                        textEndIndex_r     <= moonMsgLen;                        
                                            
                    end  
                end
               
                MG_PLAY_LEVEL_2: begin
                        // 'MOON'                 
                    if(px_i == moonTextX && py_i == moonTextY) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 0;   
                        msg_select_r    <= MOON_SEL;
                        x0              <= moonTextX;
                        y0              <= moonTextY; 
                        textScale_r     <= 2; 
                        textColor       <= MED_RED;
                        textEndIndex_r     <= moonMsgLen;                        
                                            
                    end   
                end 

                MG_PLAY_LEVEL_3: begin
                            // 'MOON'
                    if(px_i == moonTextX && py_i == moonTextY) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 0;   
                        msg_select_r    <= MOON_SEL;
                        x0              <= moonTextX;
                        y0              <= moonTextY; 
                        textScale_r     <= 2; 
                        textColor       <= RED;
                        textEndIndex_r     <= moonMsgLen;                        
                                            
                    end 
                    //if (px_i - x0 == charWidth_w) begin     // check value                 
                    //    if(charCount >= 3) begin
                    //        //charCount   <= 0;
                    //        x0          <= MOON_TXT;
                    //    end
                    //    else begin
                    //        //charCount   <= charCount + 1;
                    //        x0          <= x0 + dispWidth_w;    // increment x0 with gap for next character
                    //    end
                    //end 
                    //
                    //y0                  <= MOON_TXTY;
                    //textScale_r         <= 2; 
                    //textColor           <= RED;      
                    ////charSelect_r        <= MOON_TXT[charCount];             
                        
                end
                MG_LEVEL_TRANSITION: begin
                    //if(px_i == 224 && py_i == lineStart_y_r[1]) begin 
                    //    textStart_r     <= 1;    
                    //    textStartIndex_r<= 0;
                    //    msg_select_r    <= 5;  
                    //    x0              <= 224;
                    //    y0              <= lineStart_y_r[1]; 
                    //    textScale_r     <= 4; 
                    //    textColor       <= WHITE;
                    //    textEndIndex_r     <= 6;                       
                    //                        
                    //end                 
                    if(px_i == 224 && py_i == lineStart_y_r[1]) begin 
                        textStart_r     <= 1;    
                        textStartIndex_r<= 0;
                        msg_select_r    <= SUCCESS_SEL;  
                        x0              <= 224;
                        y0              <= lineStart_y_r[1]; 
                        textScale_r     <= 4; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 6;                       
                                            
                    end                    
                    else if(px_i == startMsgX+16 && py_i == lineStart_y_r[12]) begin//ANY_KEY_START_TXTY + 16 * 3) begin 
                        textStart_r     <= 1;    
                        textStartIndex_r<= 0;
                        msg_select_r    <= FIRE_START_SEL;  
                        x0              <= startMsgX+16;
                        y0              <= lineStart_y_r[12]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 18;                       
                                            
                    end                 
                end
                MG_PLAYERWIN: begin
                    if(px_i == 224 && py_i == lineStart_y_r[1]) begin 
                        textStart_r     <= 1;    
                        textStartIndex_r<= 0;
                        msg_select_r    <= SUCCESS_SEL;  
                        x0              <= 224;
                        y0              <= lineStart_y_r[1]; 
                        textScale_r     <= 4; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 6;                       
                                            
                    end                 
 
                    else if(px_i == startMsgX+16*3 && py_i == lineStart_y_r[7]) begin//ANY_KEY_START_TXTY + 16 * 3) begin 
                        textStart_r     <= 1;    
                        textStartIndex_r<= 0;
                        msg_select_r    <= ESCAPE_SEL;  
                        x0              <= startMsgX+16*3;
                        y0              <= lineStart_y_r[7]; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 15;                       
                                            
                    end 
                    else if(px_i == startMsgX+9*16 && py_i == lineStart_y_r[8]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 0;   
                        msg_select_r    <= MOON_SEL;
                        x0              <= startMsgX+9*16 ;
                        y0              <= lineStart_y_r[8]; 
                        textScale_r     <= 2; 
                        textColor       <= RED;
                        textEndIndex_r  <= moonMsgLen;                        
                                            
                    end
                    
                    else if(px_i == startMsgX-16 && py_i == lineStart_y_r[12]) begin//ANY_KEY_START_TXTY + 16 * 3) begin 
                        textStart_r     <= 1;    
                        textStartIndex_r<= 0;
                        msg_select_r    <= ANY_KEY_REPLAY_SEL;  
                        x0              <= startMsgX-16;
                        y0              <= lineStart_y_r[12]; 
                        textScale_r     <= 2; 
                        textColor       <= BLACK;
                        textEndIndex_r  <= 22;                       
                                            
                    end                 
                end 
                MG_GAMEOVER : begin 
                    if(px_i == 192 && py_i == lineStart_y_r[17]) begin 
                        textStart_r     <= 1;   
                        textStartIndex_r<= 0;   
                        msg_select_r    <= GAME_OVER_SEL;
                        x0              <= 192;
                        y0              <= lineStart_y_r[17]; 
                        textScale_r     <= 4; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= gameOverTextLen;                        
                                            
                    end   
                    //else if(px_i == startMsgX-16 && py_i == startMsgY) begin 
                    //    textStart_r     <= 1;    
                    //    textStartIndex_r<= 0;
                    //    msg_select_r    <= 4;  
                    //    x0              <= startMsgX-16;
                    //    y0              <= startMsgY; 
                    //    textScale_r     <= 2; 
                    //    textColor       <= WHITE;
                    //    textEndIndex_r     <= 22;                       
                    //                        
                    //end  
                    else if(px_i == startMsgX-16 && py_i == startMsgY) begin 
                        textStart_r     <= 1;    
                        textStartIndex_r<= 0;
                        msg_select_r    <= FWD_LEVEL_RETRY_SEL;  
                        x0              <= startMsgX-16;
                        y0              <= startMsgY; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 23;                       
                                            
                    end  
                    else if(px_i == startMsgX-32 && py_i == startMsgY + 16) begin 
                        textStart_r     <= 1;    
                        textStartIndex_r<= 0;
                        msg_select_r    <= GAME_RESTART_SEL;  
                        x0              <= startMsgX-32;
                        y0              <= startMsgY+16; 
                        textScale_r     <= 2; 
                        textColor       <= WHITE;
                        textEndIndex_r     <= 25;                       
                                            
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

assign charSelect_w = (msg_select_r == ANY_KEY_START_SEL)   ? ANY_KEY_START_TXT     [ charCount ] :
                      (msg_select_r == MOON_GAME_SEL)       ? MOON_GAME_TXT         [ charCount ] :  
                      (msg_select_r == MOON_SEL)            ? MOON_TXT              [ charCount ] :  
                      (msg_select_r == GAME_OVER_SEL)       ? GAME_OVER_TXT         [ charCount ] :  
                      (msg_select_r == ANY_KEY_REPLAY_SEL)  ? ANY_KEY_REPLAY_TXT    [ charCount ] : 
                      (msg_select_r == SUCCESS_SEL)         ? SUCCESS_TXT           [ charCount ] : 
                      (msg_select_r == LEVEL_123_SEL)       ? LEVEL_123_TXT         [ charCount ] : 
                      (msg_select_r == LEVEL_NUM_SEL)       ? LEVEL_NUM_TXT         [ charCount ] :
                      (msg_select_r == FWD_LEVEL_RETRY_SEL) ? FWD_LEVEL_RETRY_TXT   [ charCount ] : 
                      (msg_select_r == GAME_RESTART_SEL)    ? GAME_RESTART_TXT      [ charCount ] :      
                      (msg_select_r == DIFFICULTY_SEL)      ? DIFFICULTY_TXT        [ charCount ] :  
                      (msg_select_r == FIRE_START_SEL)      ? FIRE_START_TXT        [ charCount ] : 
                      (msg_select_r == ESCAPE_SEL)        ? ESCAPE_TXT          [ charCount ] :`SP;

assign textScale_w  = textScale_r >> 1;                     // if scale == 2, shift = 1

assign charWidth_w  = C_W << textScale_w;                   // if scale == 2, shift 1 := (mult by 2)
assign charHeight_w = C_H << textScale_w;                   // if scale == 2, shift 1 := (mult by 2)

assign dispWidth_w  = charWidth_w + (GAP << textScale_w);   // total x-pixels of character including gap btwn it and the next character

assign textActive_o = text_active_w;                        // text pixels are active
assign color_o      = text_active_w ? textColor : GRN;



endmodule
