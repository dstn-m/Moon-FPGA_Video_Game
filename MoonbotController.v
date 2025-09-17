`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 09/14/2025 
// Design Name: 
// Module Name: MoonbotController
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


module MoonbotController #(
                           `include "MoonGameParams.v"
                           ,
                           `include "MoonGameMapParams.v"
                           )
    (
    input clk_i, rst_i, fwd_i, rvs_i,
    input frameRefresh_i, player_dir_i, fire_i,
    input [10:0] pix_x, pix_y, 
    input [9:0]player_x_i, player_y_i,
    input [MAPMEM_BITS-1:0] mapROM_current_bytes_i,
    input [MAP_X_ABS_BITS:0]abs_x_max_curr_i, abs_x0_curr_i, 
	output moonbotActive_o, test_o, 
           moonROM_busy_o,
    output [MAP_MEM_SIZE-1:0] moonROM_addr_o,       
    output [11:0] color_o
	
    );

reg moonROM_busy_r = TRUE;
assign moonROM_busy_o = moonROM_busy_r;
assign moonROM_addr_o = bRAM_load_addr_r;

localparam RAM_ST_BITS                  = 3,  
           BOT_ST_BITS                  = 4,
           BOT_SEQ_BITS                 = 2,
           WALK_ST_BITS                 = 1,
           ATTACK_ST_BITS               = 2;
                                        
localparam BOT_RAM_INIT_ADDR            = 3'b000,
           BOT_RAM_GET_DATA_0           = 3'b001,
           BOT_RAM_GET_DATA_1           = 3'b010,
           BOT_RAM_GET_DATA_2           = 3'b011,
           BOT_RAM_GET_DATA_3           = 3'b100, 
           BOT_RAM_SET_ADDR             = 3'b101,
           BOT_RAM_LOAD_DONE            = 3'b110,
           BOT_RAM_LOAD_IDLE            = 3'b111;

reg [RAM_ST_BITS-1:0] bRAM_load_st_r    = BOT_RAM_INIT_ADDR;    // state register for loading the botRAM
reg [MAP_X_ABS_BITS:0]bRAM_load_addr_r  = 0;                    // counter for indexing through the map ROM

           
localparam BOT_CTLR_INIT_LOAD           = 4'b0000,
           BOT_CTLR_IDLE                = 4'b0001,
           BOT_CTLR_CHECK_NEXT_BOT      = 4'b0010,
           BOT_CTLR_LOAD_IN_FRAME_BOTS  = 4'b0011,
           BOT_CTLR_CHECK_DAMAGE        = 4'b0100,
           BOT_CTLR_CHECK_PROCESS       = 4'b0101,
           BOT_CTLR_PROCESS_WALK        = 4'b0110,
           BOT_CTLR_PROCESS_ATTACK      = 4'b0111, 
           BOT_CTLR_PROCESS_DEAD        = 4'b1000,
           BOT_CTLR_PROCESS_DONE        = 4'b1001,
           BOT_CTLR_REG_UPDATE          = 4'b1010;

reg [BOT_ST_BITS-1:0] botControllerState_r = BOT_CTLR_INIT_LOAD; // bot controller states
           
localparam WALKING_LEFT                 = 1'b0,
           WALKING_RIGHT                = 1'b1;
        
localparam BOT_AIM                      = 2'b00,
           BOT_FIRE                     = 2'b01,
           BOT_WAIT                     = 2'b10;
           
localparam BOT_SEQ_WALK                 = 2'b10,
           BOT_SEQ_ATTACK               = 2'b01,
           BOT_SEQ_DEAD                 = 2'b00;
          
           
localparam BOT_ATTACK_X_THRESH  = COL_WIDTH*4;    

//////////////////////
reg [MAX_BOT_CNT_BITS-1:0]  botRAM_count_r = 0;                         // track the number of robots in the map   
reg [MAX_BOT_CNT_BITS-1:0]  botsEncountered_r = 0;                      // track bots encountered during gameplay
reg[MAX_BOTS_PER_FRAME-1:0] inFrameBots_r = 0;                          // track # of bots are in frame 

reg[MAX_BOT_CNT_BITS-1:0]   inFrameBots_ID_r[MAX_BOTS_PER_FRAME-1:0];   // track count ID of bots in frame 

reg[MAX_BOTS_PER_FRAME-1:0] inFrame_head_r = (MAX_BOTS_PER_FRAME-1), 
                            inFrame_tail_r = 0,
                            inFrame_index_r= 0;
//////////////////////
reg [MAP_X_ABS_BITS:0]botRAM_abs_x_r[0:MAX_BOT_CNT];                    // bot absolute x coordinate 
reg [9:0] botRAM_local_x_r[0:MAX_BOTS_PER_FRAME];                              // bot local x coordinate 
reg [9:0] botRAM_y_r[0:MAX_BOT_CNT];                                    // bot y coordinate
reg botRam_dir_r[0:MAX_BOT_CNT]; 
reg [4:0] botRAM_seq_counter_r[0:MAX_BOT_CNT];                          // counter for animating action sequences - attack/walking 
reg [1:0] botRAM_process_st_r[0:MAX_BOT_CNT];                           // bot seq status 1 = attack, 2 = walking, 0 = dead                     
            
reg[ATTACK_ST_BITS-1:0] botRAM_attack_st_r[0:MAX_BOT_CNT];              // bot attack states 
reg botRAM_walk_st_r[0:MAX_BOT_CNT];                                    // bot walking states 
reg botRAM_frame_status_r[0:MAX_BOT_CNT];                               // bot frame status 1 = in frame, 0 = out of frame        
            
// TEMP REGISTERS           
reg[ATTACK_ST_BITS-1:0] temp_attack_st_r;                               // bot attack states 
reg temp_walk_st_r;                                                     // bot walking states 

reg [MAP_X_ABS_BITS:0]temp_abs_x_r;
reg temp_walk_active_r, temp_attack_active_r;

  
         

//////////////////////////////////////////////////////////////////////
// ROMS 
///////////////////////////////////
localparam BOT_WALK_OFFSET_R1 = 0,
           BOT_WALK_OFFSET_R2 = 64,
           BOT_WALK_OFFSET_L1 = 128,
           BOT_WALK_OFFSET_L2 = 192,
           BOT_DEAD_OFFSET    = 256;
reg[5:0] bot_col_r;//[MAX_BOTS_PER_FRAME-1:0];
reg[8:0] bot_row_r,//[MAX_BOTS_PER_FRAME-1:0], 
         bot_offset_r[MAX_BOTS_PER_FRAME-1:0];           


assign bot_col_r[gi] = pix_x - botRAM_local_x_r[0];
assign bot_row_r[gi] = pix_y - botRAM_y_r[0]; //+ laser_offset_w[gi];

assign moonBot_active_w[0] = (inFrameBots_r[0] == TRUE) &&
                                ((pix_x >= botRAM_local_x_r[0]) && (pix_x < (botRAM_local_x_r[0] + MBOT_XY)) &&
                                (pix_y >= botRAM_y_r[0]) && (pix_y < (botRAM_y_r[0] + MBOT_XY))); 
           
           
wire [MAX_BOTS_PER_FRAME-1:0]moonBot_active_w;           
reg[14:0] moonBot_addr_r;
wire[11:0] moonBot_color;
assign color_o = moonBot_active_w[0] ? moonBot_color : BLACK;
///////////////////////////////////
moonbot_rom BOT_ROM (.clk_i(clk_i), .addr(moonBot_addr_r), .color_o(moonBot_color));
//////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////
// LOAD botRAM REGISTERS AT STARTUP
always @ (posedge clk_i) begin 
    if(rst_i) begin
        // reload botRAM 
		bRAM_load_st_r          <= BOT_RAM_INIT_ADDR;
        bRAM_load_addr_r        <= 0;
        moonROM_busy_r          <= TRUE;     
        botRAM_count_r          <= 0;
        
        botControllerState_r    <= BOT_CTLR_INIT_LOAD;
        botsEncountered_r       <= 0;
        
        
        inFrame_head_r <= (MAX_BOTS_PER_FRAME-1); 
        inFrame_tail_r <= 0;
        inFrame_index_r<= 0;
    end
    else begin
        
        //////////////////////
        // LOAD THE RAM 
        //////////////////////
        case(bRAM_load_st_r)
            BOT_RAM_INIT_ADDR  : begin 
                moonROM_busy_r   <= TRUE;
                bRAM_load_addr_r <= 0;
                
                bRAM_load_st_r  <= BOT_RAM_GET_DATA_0;
            end 
            BOT_RAM_GET_DATA_0 : begin 
                if(mapROM_current_bytes_i[0]) begin 
                    botRAM_count_r                                      <= botRAM_count_r + 1;
                    botRAM_process_st_r[botRAM_count_r]                 <= BOT_SEQ_WALK;
                    botRAM_walk_st_r[botRAM_count_r]                    <= WALKING_LEFT;
                    botRAM_attack_st_r[botRAM_count_r]                  <= BOT_AIM;
                    botRAM_seq_counter_r[botRAM_count_r]                <= 0;
                                                        
                    botRAM_abs_x_r[botRAM_count_r]                      <= COL_WIDTH * bRAM_load_addr_r + MBOT_X_INIT_OFFSET;
                    botRAM_y_r[botRAM_count_r]                          <= LEVEL0;
                    botRAM_frame_status_r[botRAM_count_r]               <= FALSE;                   
                end 
                bRAM_load_st_r <= BOT_RAM_GET_DATA_1;
            end 
            BOT_RAM_GET_DATA_1 : begin 
                if(mapROM_current_bytes_i[8]) begin 
                    botRAM_count_r                                      <= botRAM_count_r + 1;
                    botRAM_process_st_r[botRAM_count_r]                 <= BOT_SEQ_WALK;
                    botRAM_walk_st_r[botRAM_count_r]                    <= WALKING_LEFT;
                    botRAM_attack_st_r[botRAM_count_r]                  <= BOT_AIM;
                    botRAM_seq_counter_r[botRAM_count_r]                <= 0;
                                                        
                    botRAM_abs_x_r[botRAM_count_r]                      <= COL_WIDTH * bRAM_load_addr_r + MBOT_X_INIT_OFFSET;
                    botRAM_y_r[botRAM_count_r]                          <= LEVEL0;
                    botRAM_frame_status_r[botRAM_count_r]               <= FALSE;                    
                end 
                bRAM_load_st_r <= BOT_RAM_GET_DATA_2;            
            
            end 
            BOT_RAM_GET_DATA_2 : begin 
                if(mapROM_current_bytes_i[16]) begin 
                    botRAM_count_r                                      <= botRAM_count_r + 1;
                    botRAM_process_st_r[botRAM_count_r]                 <= BOT_SEQ_WALK;
                    botRAM_walk_st_r[botRAM_count_r]                    <= WALKING_LEFT;
                    botRAM_attack_st_r[botRAM_count_r]                  <= BOT_AIM;
                    botRAM_seq_counter_r[botRAM_count_r]                <= 0;
                                                        
                    botRAM_abs_x_r[botRAM_count_r]                      <= COL_WIDTH * bRAM_load_addr_r + MBOT_X_INIT_OFFSET;
                    botRAM_y_r[botRAM_count_r]                          <= LEVEL0;
                    botRAM_frame_status_r[botRAM_count_r]               <= FALSE;                   
                end 
                bRAM_load_st_r <= BOT_RAM_GET_DATA_3;            
            
            end 
            BOT_RAM_GET_DATA_3 : begin 
                if(mapROM_current_bytes_i[24]) begin 
                    botRAM_count_r                                      <= botRAM_count_r + 1;
                    botRAM_process_st_r[botRAM_count_r]                 <= BOT_SEQ_WALK;
                    botRAM_walk_st_r[botRAM_count_r]                    <= WALKING_LEFT;
                    botRAM_attack_st_r[botRAM_count_r]                  <= BOT_AIM;
                    botRAM_seq_counter_r[botRAM_count_r]                <= 0;
                                                        
                    botRAM_abs_x_r[botRAM_count_r]                      <= COL_WIDTH * bRAM_load_addr_r + MBOT_X_INIT_OFFSET;
                    botRAM_y_r[botRAM_count_r]                          <= LEVEL0;
                    botRAM_frame_status_r[botRAM_count_r]               <= FALSE;                    
                end 
                bRAM_load_st_r <= BOT_RAM_SET_ADDR;            
            
            end 
            BOT_RAM_SET_ADDR   : begin 
                if(bRAM_load_addr_r < MAP_MAX_ADDR) begin 
                    bRAM_load_addr_r                    <= bRAM_load_addr_r + 1 ;               
                    bRAM_load_st_r                      <= BOT_RAM_GET_DATA_0;       
                end                 
                else begin              
                    bRAM_load_st_r                      <= BOT_RAM_LOAD_DONE;
                end 
            
            end 
            BOT_RAM_LOAD_DONE  : begin 
            
                bRAM_load_st_r                          <= BOT_RAM_LOAD_IDLE;            
            end 
            BOT_RAM_LOAD_IDLE  : begin 
                bRAM_load_st_r                          <= BOT_RAM_LOAD_IDLE;             
                moonROM_busy_r                          <= FALSE;
            end 
            default: begin 
                bRAM_load_addr_r                        <= 0;
                moonROM_busy_r                          <= TRUE;
                                
                bRAM_load_st_r                          <= BOT_RAM_INIT_ADDR;
                bRAM_load_addr_r                        <= 0;                
                                
            end 
        endcase     
        //////////////////////
        // CONTROL THE MOONBOTS  
        //////////////////////            
        case(botControllerState_r) 
            BOT_CTLR_INIT_LOAD       : begin 
            //// wait until RAM is loaded 
                if(bRAM_load_st_r == BOT_RAM_LOAD_IDLE) begin
                    botControllerState_r <= BOT_CTLR_IDLE;
                end 
                else begin 
                    botControllerState_r <= BOT_CTLR_INIT_LOAD;                 
                end 
            
            end 
            BOT_CTLR_IDLE            : begin 
            //// wait for next frome
                if(frameRefresh_i) begin
                    botControllerState_r <= BOT_CTLR_CHECK_NEXT_BOT;
                end 
                else begin 
                    botControllerState_r <= BOT_CTLR_IDLE;                 
                end                     
            end 
            BOT_CTLR_CHECK_NEXT_BOT    : begin
            //// check for active bots - if next bot is in frame, load ID into circular buffer 
                if(botRAM_abs_x_r[botsEncountered_r] <= abs_x_max_curr_i) begin
                    inFrameBots_ID_r[inFrame_head_r] <= botsEncountered_r;      // set ID of in-frame bot to number of next bot 
                    inFrameBots_r[inFrame_head_r]    <= TRUE;                   // indicate this bot is active 
                    inFrame_head_r                   <= inFrame_head_r + 1;     // increment head / tail
                    inFrame_tail_r                   <= inFrame_tail_r + 1;      
                    botsEncountered_r                <= botsEncountered_r + 1;  // increment bots encountered
                end
            //// if no new bots, proceed to process any bots already in-frame          
                else begin 
                    inFrame_index_r      <= 0;
                    botControllerState_r <= BOT_CTLR_LOAD_IN_FRAME_BOTS;
                end    
                
            end 
            BOT_CTLR_LOAD_IN_FRAME_BOTS : begin 
            //// check if bots in circ buffer are still in frame 
                if(botRAM_abs_x_r[inFrameBots_ID_r[inFrame_index_r]]<= abs_x_max_curr_i  && 
                   abs_x0_curr_i <= botRAM_abs_x_r[inFrameBots_ID_r[inFrame_index_r]]) begin
                   // check if bot status = dead 
                    if(botRAM_process_st_r[inFrameBots_ID_r[inFrame_index_r]] ==  BOT_SEQ_DEAD) begin 
                        botControllerState_r <= BOT_CTLR_PROCESS_DEAD;
                        
                    end
                    // if bot is not dead, check for damage incurred in previous frame                
                    else
                        botControllerState_r <= BOT_CTLR_CHECK_DAMAGE;
                end
                else begin
                // indicate this bot is inactive
                    inFrameBots_r[inFrame_index_r]    <=  FALSE;
                    // all bots checked, proceed to idle 
                    if(inFrame_index_r == MAX_BOTS_PER_FRAME-1) begin
                        botControllerState_r              <= BOT_CTLR_IDLE;                        
                    end
                    // increment index to check next bot in buffer 
                    else begin
                        inFrame_index_r                   <= inFrame_index_r + 1;
                        botControllerState_r              <= BOT_CTLR_LOAD_IN_FRAME_BOTS;
                    end                       
                end 
            
            end 
            BOT_CTLR_CHECK_DAMAGE    : begin 
            //// check if current bot is damaged
                // if damage == crit, go to dead 
                botControllerState_r <= BOT_CTLR_CHECK_PROCESS;
            
            end 
            BOT_CTLR_CHECK_PROCESS     : begin 
            //// check for next state of bot
                if(botRAM_process_st_r[inFrameBots_ID_r[inFrame_index_r]] ==  BOT_SEQ_DEAD) begin
                    botControllerState_r <= BOT_CTLR_PROCESS_DONE;//BOT_CTLR_PROCESS_DEAD;
                
                end
                else if (botRAM_process_st_r[inFrameBots_ID_r[inFrame_index_r]] ==  BOT_SEQ_ATTACK) begin
                    botControllerState_r <= BOT_CTLR_PROCESS_DONE;//BOT_CTLR_PROCESS_ATTACK;                
                end
                else begin 
                    botControllerState_r <= BOT_CTLR_PROCESS_DONE;//BOT_CTLR_PROCESS_WALK;                
                end 
                
                
            end 
            BOT_CTLR_PROCESS_WALK    : begin 
            //// bot is walking 
                botControllerState_r <= BOT_CTLR_REG_UPDATE;            
            end 
            BOT_CTLR_PROCESS_ATTACK  : begin 
            //// bot is attacking 
                botControllerState_r <= BOT_CTLR_REG_UPDATE;            
            end 
            BOT_CTLR_PROCESS_DEAD    : begin 
            //// bot is dead 
                
                botControllerState_r <= BOT_CTLR_REG_UPDATE;            
            
            end 
            BOT_CTLR_PROCESS_DONE    : begin 
            //// sequence complete
                botControllerState_r <= BOT_CTLR_REG_UPDATE;
            end 
            BOT_CTLR_REG_UPDATE      : begin 
            //// update registers 
                     
                if(inFrame_index_r == MAX_BOTS_PER_FRAME-1) begin 
                    
                    inFrame_index_r <= 0;
                    botControllerState_r <= BOT_CTLR_IDLE;                    
                end 
                else begin 
                    inFrame_index_r <= inFrame_index_r + 1;  
                    botControllerState_r <= BOT_CTLR_LOAD_IN_FRAME_BOTS;                    
                end 
            
            end 
            default : begin 
            /////
                bRAM_load_st_r          <= BOT_RAM_INIT_ADDR;
                botControllerState_r    <= BOT_CTLR_INIT_LOAD;            
            
            end
        endcase 
/*
        //////////////////////
        // MOONBOT ATTACK SEQ  
        //////////////////////        
        case (temp_attack_st_r)
            BOT_AIM  : begin 
            
            end
            BOT_FIRE : begin 
            
            end 
            BOT_WAIT : begin 
            
            end 
            default  : begin 
                temp_attack_st_r <= BOT_WAIT;
            end 
        
        endcase 
        //////////////////////
        // MOONBOT WALK SEQ  
        //////////////////////           
        case (temp_walk_st_r)
            WALKING_LEFT    : begin 
            
            end 
            WALKING_RIGHT   : begin 
            
            end 
            default         : begin 
                temp_walk_st_r <= temp_walk_st_r;
            end 
        endcase 
*/        
    end 
end     

// get local x-coordinates for bots in frame 
genvar i;
always @ (*) begin : LOCAL_X_COOR
    for (i = 0; i < MAX_BOTS_PER_FRAME; i = i + 1) begin 
        if(inFrameBots_r[i] == TRUE) begin 
            botRAM_local_x_r[i] =  botRAM_abs_x_r[inFrameBots_ID_r[i]] - abs_x_max_curr_i;    
        end 
    end 
end  


	
endmodule