`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Enineer: 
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
    input [3:0] mapROM_current_bytes_i,
    input [MAP_X_ABS_BITS:0]abs_x_max_curr_i, abs_x0_curr_i, 
    //output [11:0]botaddr0,
    output [7:0] test_o,
	output moonbotActive_o, //test_o, 
           moonROM_busy_o,
    output [MAP_MEM_SIZE-1:0] moonROM_addr_o,       
    output [11:0] color_o
	
    );
//////////////////////
// USE BIT MASKS TO SELECT ACTIVE BOTS FOR EVEN AND ODD ROMS - 
// UPDATE THIS IF INCREASING/DECREASING MAX BOTS PER FRAME
//////////////////////
localparam ODD_MASK     = 8'b10101010,
           EVEN_MASK    = 8'b01010101;

reg moonROM_busy_r = TRUE;


localparam RAM_ST_BITS                  = 4,  
           BOT_ST_BITS                  = 4,
           BOT_SEQ_BITS                 = 2,
           WALK_ST_BITS                 = 1,
           ATTACK_ST_BITS               = 2;
                                        
localparam BOT_RAM_INIT_ADDR            = 4'b0000,
           BOT_RAM_GET_DATA_0           = 4'b0001,
           BOT_RAM_GET_DATA_1           = 4'b0010,
           BOT_RAM_GET_DATA_2           = 4'b0011,
           BOT_RAM_GET_DATA_3           = 4'b0100, 
           BOT_RAM_SET_ADDR             = 4'b0101,
           BOT_RAM_BUF_CYCLE            = 4'b0110,
           BOT_RAM_LOAD_DONE            = 4'b0111,
           BOT_RAM_LOAD_IDLE            = 4'b1000;

reg [RAM_ST_BITS-1:0] bRAM_load_st_r    = BOT_RAM_INIT_ADDR;    // state register for loading the bot_arr
reg [MAP_X_ABS_BITS:0]bRAM_load_addr_r  = 0;                    // counter for indexing through the map ROM

           
localparam BOT_CTLR_INIT_LOAD           = 4'b0000,
           BOT_CTLR_IDLE                = 4'b0001,
           BOT_CTLR_CHECK_BOT_RIGHT     = 4'b0010,
           BOT_CTLR_CHECK_BOT_LEFT      = 4'b0011,
           BOT_CTLR_CHECK_BUFFER_BOTS   = 4'b0100,
           BOT_CTLR_CHECK_DAMAGE        = 4'b0101,
           BOT_CTLR_CHECK_PROCESS       = 4'b0110,
           BOT_CTLR_PROCESS_WALK        = 4'b0111, 
           BOT_CTLR_PROCESS_ATTACK      = 4'b1000,
           BOT_CTLR_PROCESS_DYING       = 4'b1001,
           BOT_CTLR_PROCESS_DEAD        = 4'b1010,
           BOT_CTLR_PROCESS_DONE        = 4'b1011,
           BOT_CTLR_REG_UPDATE          = 4'b1100;

reg [BOT_ST_BITS-1:0] botControllerState_r = BOT_CTLR_INIT_LOAD; // bot controller states
           
localparam WALKING_LEFT                 = 1'b0,
           WALKING_RIGHT                = 1'b1;
        
localparam BOT_AIM                      = 2'b00,
           BOT_FIRE                     = 2'b01,
           BOT_WAIT                     = 2'b10;
           
localparam BOT_SEQ_WALK                 = 2'b10,
           BOT_SEQ_ATTACK               = 2'b01,
           BOT_SEQ_DEAD                 = 2'b00;
           
localparam BOT_DIR_LEFT                 = 1,
           BOT_DIR_RIGHT                = 0;
localparam BOT_WALK_INC                 = 1;          
           
localparam BOT_ATTACK_X_THRESH  = COL_WIDTH*4;    

//////////////////////
reg [MAX_BOT_CNT_BITS-1:0]  bot_arr_count_r = 0;                         // track the number of robots in the map   
reg [MAX_BOT_CNT_BITS-1:0]  inFrame_max_index_r = 0,
                            inFrame_min_index_r = 0;                             // track bots encountered during gameplay
reg[MAX_BOT_CNT_BITS-1:0]inFrame_index_r= 0;
reg[MAX_BOT_CNT_BITS-1:0]inFrame_botID_e_r, inFrame_botID_o_r;
//////////////////////
reg [MAP_X_ABS_BITS:0] abs_x_r;
reg [MAP_X_ABS_BITS:0]bot_arr_abs_x_r[0:MAX_BOT_CNT - 1];                    // bot absolute x coordinate 
reg [10:0] bot_arr_y_r[0:MAX_BOT_CNT - 1];                                    // bot y coordinate
reg bot_arr_dir_r[0:MAX_BOT_CNT - 1];                                        // bot direction 
reg [4:0] bot_arr_seq_counter_r[0:MAX_BOT_CNT - 1];                          // counter for animating action sequences - attack/walking 
reg [1:0] bot_arr_process_st_r[0:MAX_BOT_CNT - 1];                           // bot seq status 1 = attack, 2 = walking, 0 = dead                     
reg[6:0] bot_arr_x_increment_r[0:MAX_BOT_CNT - 1];            
            
reg[ATTACK_ST_BITS-1:0] bot_arr_attack_st_r[0:MAX_BOT_CNT - 1];              // bot attack states 
reg bot_arr_walk_st_r[0:MAX_BOT_CNT - 1];                                    // bot walking states 
reg bot_arr_frame_status_r[0:MAX_BOT_CNT - 1];                               // bot frame status 1 = in frame, 0 = out of frame        
            
// TEMP REGISTERS           
reg[ATTACK_ST_BITS-1:0] temp_attack_st_r;                               // bot attack states 
reg temp_walk_st_r;                                                     // bot walking states 

reg [MAP_X_ABS_BITS:0]temp_abs_x_r;
reg walk_active_r, temp_attack_active_r;

  
         

//////////////////////////////////////////////////////////////////////
// ROMS 
///////////////////////////////////

localparam BOT_WALK_OFFSET_R1 = 0,
           BOT_WALK_OFFSET_R2 = 64,
           BOT_WALK_OFFSET_L1 = 128,
           BOT_WALK_OFFSET_L2 = 192,
           BOT_DEAD_OFFSET    = 256;
reg[5:0] bot_col_r[0:MAX_BOTS_PER_FRAME-1], 
         bot_col_mux_e_r,
         bot_col_mux_o_r;//[MAX_BOTS_PER_FRAME-1:0];
reg[8:0] bot_row_r[0:MAX_BOTS_PER_FRAME-1], 
         bot_row_mux_e_r,
         bot_row_mux_o_r; //[MAX_BOTS_PER_FRAME-1:0], 
wire[8:0]bot_offset_e_w, bot_offset_o_w;           
          
           
reg [MAX_BOTS_PER_FRAME-1:0]moonBot_active_r = 0;           
wire[14:0] moonBot_addr_e_w, moonBot_addr_o_w;
wire[11:0] moonBot_color_e, moonBot_color_o;

//assign bot_col_r = pix_x - bot_arr_local_x_w[inFrameBots_ID_r[inFrame_max_index_r-1]];
//assign bot_row_r = pix_y - bot_arr_y_r[inFrameBots_ID_r[inFrame_max_index_r-1]]; //+ laser_offset_w[i];



assign color_o = (|(moonBot_active_r & EVEN_MASK) &&  moonBot_color_e != GRN) ? moonBot_color_e :
                 (|(moonBot_active_r & ODD_MASK) &&  moonBot_color_o != GRN) ? moonBot_color_o : GRN;
///////////////////////////////////
// utilize two roms to allow overlapping bots - one rom for even indices and one for odd
moonbot_rom BOT_ROM_E (.clk_i(clk_i), .addr(moonBot_addr_e_w), .color_o(moonBot_color_e));
moonbot_rom BOT_ROM_O (.clk_i(clk_i), .addr(moonBot_addr_o_w), .color_o(moonBot_color_o));
//////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////
integer i;
initial begin 
    for (i = 0; i < MAX_BOTS_PER_FRAME - 1; i = i + 1) begin
        bot_col_r[i]          <= 0;
        bot_row_r[i]          <= 0;    
    end 
    for (i = 0; i < MAX_BOT_CNT; i = i + 1) begin
        bot_arr_process_st_r[i]                 <= BOT_SEQ_WALK;
        bot_arr_walk_st_r[i]                    <= WALKING_LEFT;
        bot_arr_attack_st_r[i]                  <= BOT_AIM;
        bot_arr_seq_counter_r[i]                <= 0;
        bot_arr_dir_r[i]                        <= BOT_DIR_LEFT;                                     
        bot_arr_abs_x_r[i]                      <= 0;
        bot_arr_y_r[i]                          <= MAX_Y_CNT;
        bot_arr_x_increment_r[i]                <= MBOT_XY;
        bot_arr_frame_status_r[i]               <= FALSE;  
    end    
    
end  
// LOAD bot_arr REGISTERS AT STARTUP
always @ (posedge clk_i) begin 
    if(rst_i) begin
        // reload bot_arr 
		bRAM_load_st_r          <= BOT_RAM_INIT_ADDR;
        bRAM_load_addr_r        <= 0;
        moonROM_busy_r          <= TRUE;     
        bot_arr_count_r          <= 0;
        
        botControllerState_r    <= BOT_CTLR_INIT_LOAD;
           
        inFrame_max_index_r <= 0;//(MAX_BOTS_PER_FRAME-1); 
        inFrame_min_index_r <= 0;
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
                
                bRAM_load_st_r  <= BOT_RAM_BUF_CYCLE;
            end 
            BOT_RAM_GET_DATA_0 : begin 
                if(mapROM_current_bytes_i[0]) begin 
                    bot_arr_count_r                                       <= bot_arr_count_r + 1;
                    bot_arr_process_st_r[bot_arr_count_r]                 <= BOT_SEQ_WALK;
                    bot_arr_walk_st_r[bot_arr_count_r]                    <= WALKING_LEFT;
                    bot_arr_attack_st_r[bot_arr_count_r]                  <= BOT_AIM;
                    bot_arr_seq_counter_r[bot_arr_count_r]                <= 0;
                    bot_arr_dir_r[bot_arr_count_r]                        <= BOT_DIR_LEFT;                                     
                    bot_arr_abs_x_r[bot_arr_count_r]                      <= bRAM_load_addr_r << 6;//COL_WIDTH * bRAM_load_addr_r;
                    bot_arr_y_r[bot_arr_count_r]                          <= LEVEL0 - BOT_Y_OFFSET;
                    bot_arr_x_increment_r[bot_arr_count_r]                <= MBOT_XY;
                    bot_arr_frame_status_r[bot_arr_count_r]               <= FALSE;                   
                end 
                bRAM_load_st_r <= BOT_RAM_GET_DATA_1;
            end 
            BOT_RAM_GET_DATA_1 : begin 
                if(mapROM_current_bytes_i[1]) begin 
                    bot_arr_count_r                                       <= bot_arr_count_r + 1;
                    bot_arr_process_st_r[bot_arr_count_r]                 <= BOT_SEQ_WALK;
                    bot_arr_walk_st_r[bot_arr_count_r]                    <= WALKING_LEFT;
                    bot_arr_attack_st_r[bot_arr_count_r]                  <= BOT_AIM;
                    bot_arr_seq_counter_r[bot_arr_count_r]                <= 0;
                    bot_arr_dir_r[bot_arr_count_r]                        <= BOT_DIR_LEFT;                                                        
                    bot_arr_abs_x_r[bot_arr_count_r]                      <= bRAM_load_addr_r << 6;//COL_WIDTH * bRAM_load_addr_r;
                    bot_arr_y_r[bot_arr_count_r]                          <= LEVEL1 - BOT_Y_OFFSET;
                    bot_arr_x_increment_r[bot_arr_count_r]                <= MBOT_XY;
                    bot_arr_frame_status_r[bot_arr_count_r]               <= FALSE;                    
                end 
                bRAM_load_st_r <= BOT_RAM_GET_DATA_2;            
            
            end 
            BOT_RAM_GET_DATA_2 : begin 
                if(mapROM_current_bytes_i[2]) begin 
                    bot_arr_count_r                                       <= bot_arr_count_r + 1;
                    bot_arr_process_st_r[bot_arr_count_r]                 <= BOT_SEQ_WALK;
                    bot_arr_walk_st_r[bot_arr_count_r]                    <= WALKING_LEFT;
                    bot_arr_attack_st_r[bot_arr_count_r]                  <= BOT_AIM;
                    bot_arr_seq_counter_r[bot_arr_count_r]                <= 0;
                    bot_arr_dir_r[bot_arr_count_r]                        <= BOT_DIR_LEFT;                                                        
                    bot_arr_abs_x_r[bot_arr_count_r]                      <= bRAM_load_addr_r << 6;//COL_WIDTH * bRAM_load_addr_r;
                    bot_arr_y_r[bot_arr_count_r]                          <= LEVEL2 - BOT_Y_OFFSET;
                    bot_arr_x_increment_r[bot_arr_count_r]                <= MBOT_XY;
                    bot_arr_frame_status_r[bot_arr_count_r]               <= FALSE;                   
                end 
                bRAM_load_st_r <= BOT_RAM_GET_DATA_3;            
            
            end 
            BOT_RAM_GET_DATA_3 : begin 
                if(mapROM_current_bytes_i[3]) begin 
                    bot_arr_count_r                                       <= bot_arr_count_r + 1;
                    bot_arr_process_st_r[bot_arr_count_r]                 <= BOT_SEQ_WALK;
                    bot_arr_walk_st_r[bot_arr_count_r]                    <= WALKING_LEFT;
                    bot_arr_attack_st_r[bot_arr_count_r]                  <= BOT_AIM;
                    bot_arr_seq_counter_r[bot_arr_count_r]                <= 0;
                    bot_arr_dir_r[bot_arr_count_r]                        <= BOT_DIR_LEFT;                                                        
                    bot_arr_abs_x_r[bot_arr_count_r]                      <= bRAM_load_addr_r << 6;//COL_WIDTH * bRAM_load_addr_r;
                    bot_arr_y_r[bot_arr_count_r]                          <= LEVEL3 - BOT_Y_OFFSET;
                    bot_arr_x_increment_r[bot_arr_count_r]                <= MBOT_XY;
                    bot_arr_frame_status_r[bot_arr_count_r]               <= FALSE;                    
                end 
                bRAM_load_st_r <= BOT_RAM_SET_ADDR;            
            
            end 
            BOT_RAM_SET_ADDR   : begin 
                if(bRAM_load_addr_r < MAP_MAX_ADDR) begin 
                    bRAM_load_addr_r                    <= bRAM_load_addr_r + 1 ;               
                    bRAM_load_st_r                      <= BOT_RAM_BUF_CYCLE;       
                end                 
                else begin              
                    bRAM_load_st_r                      <= BOT_RAM_LOAD_DONE;
                end 
            
            end 
            BOT_RAM_BUF_CYCLE   : begin 
                bRAM_load_st_r                          <= BOT_RAM_GET_DATA_0;                
            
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
                    botControllerState_r <= BOT_CTLR_CHECK_BOT_RIGHT;
                end 
                else begin 
                    botControllerState_r <= BOT_CTLR_IDLE;                 
                end                     
            end 
            BOT_CTLR_CHECK_BOT_RIGHT    : begin
            //// check for active bots - if next bot is in frame, adjust bounds of buffer  
            
                if((bot_arr_abs_x_r[inFrame_max_index_r] <= abs_x_max_curr_i) && (inFrame_max_index_r < bot_arr_count_r)) begin
                    inFrame_max_index_r <=      inFrame_max_index_r + 1;
                    if(inFrame_max_index_r - inFrame_min_index_r == MAX_BOTS_PER_FRAME) // max bots in frame, shift min index up to follow max index
                        inFrame_min_index_r <= inFrame_min_index_r + 1;
                end  
                else if((bot_arr_abs_x_r[inFrame_max_index_r-1] > abs_x_max_curr_i) && (inFrame_max_index_r > inFrame_min_index_r)) begin
                    inFrame_max_index_r <=      inFrame_max_index_r - 1;
                end
            //// if no new bots, proceed to process any bots already in-frame          
                else begin 
                    inFrame_index_r      <= inFrame_min_index_r;                              // process bots starting with the lowest index
                    botControllerState_r <= BOT_CTLR_CHECK_BOT_LEFT;
                end    
                
            end 
            BOT_CTLR_CHECK_BOT_LEFT    : begin
            //// check for active bots - if next bot is in frame, adjust bounds of buffer  
            
                if(((bot_arr_abs_x_r[inFrame_min_index_r] + MBOT_XY) < abs_x0_curr_i) && (inFrame_min_index_r < inFrame_max_index_r)) begin
                    inFrame_min_index_r <=      inFrame_min_index_r + 1;
                end
                else if((bot_arr_abs_x_r[inFrame_min_index_r-1]+ MBOT_XY >= abs_x0_curr_i) && (inFrame_min_index_r > 0)) begin
                    inFrame_min_index_r <=      inFrame_min_index_r - 1;
                    if(inFrame_max_index_r - inFrame_min_index_r == MAX_BOTS_PER_FRAME) // max bots in frame, shift max index down to follow min index
                        inFrame_max_index_r <= inFrame_max_index_r - 1;
                end                    
            //// if no new bots, proceed to process any bots already in-frame          
                else begin 
                    inFrame_index_r      <= inFrame_min_index_r;                              // process bots starting with the lowest index
                    botControllerState_r <= BOT_CTLR_CHECK_BUFFER_BOTS;
                end    
                
            end            
            BOT_CTLR_CHECK_BUFFER_BOTS : begin 
            //// check if bots in circ buffer are still in frame 
                if(bot_arr_abs_x_r[inFrame_index_r] <= abs_x_max_curr_i  && 
                   abs_x0_curr_i <= (bot_arr_abs_x_r[inFrame_index_r] + MBOT_XY)) begin
                   // check if bot status = dead 
                    if(bot_arr_process_st_r[inFrame_index_r] ==  BOT_SEQ_DEAD) begin 
                        botControllerState_r <= BOT_CTLR_PROCESS_DEAD;
                        
                    end
                    // if bot is not dead, check for damage incurred in previous frame                
                    else
                        botControllerState_r <= BOT_CTLR_CHECK_DAMAGE;
                end
                else begin
                    // all bots checked, proceed to idle 
                    if(inFrame_index_r == inFrame_max_index_r) begin
                        botControllerState_r              <= BOT_CTLR_IDLE;                        
                    end
                    // increment index to check next bot in buffer 
                    else begin
                        inFrame_index_r                   <= inFrame_index_r + 1;
                        botControllerState_r              <= BOT_CTLR_CHECK_BUFFER_BOTS;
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
                if(bot_arr_process_st_r[inFrame_index_r] ==  BOT_SEQ_DEAD) begin
                    botControllerState_r <= BOT_CTLR_PROCESS_DONE;//BOT_CTLR_PROCESS_DEAD;
                
                end
                else if (bot_arr_process_st_r[inFrame_index_r] ==  BOT_SEQ_ATTACK) begin
                    botControllerState_r <= BOT_CTLR_PROCESS_DONE;//BOT_CTLR_PROCESS_ATTACK;                
                end
                else begin 
                    botControllerState_r <= BOT_CTLR_PROCESS_WALK;  
                    walk_active_r        <= TRUE;
                end 
                
                
            end 
            BOT_CTLR_PROCESS_WALK    : begin 
            //// bot is walking 
                if(walk_active_r == FALSE) begin
                    botControllerState_r <= BOT_CTLR_REG_UPDATE; 
                end                    
            end 
            BOT_CTLR_PROCESS_ATTACK  : begin 
            //// bot is attacking 
                botControllerState_r <= BOT_CTLR_REG_UPDATE;            
            end 
            BOT_CTLR_PROCESS_DYING   : begin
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
            //// update reisters 
                     
                if(inFrame_index_r == inFrame_max_index_r) begin 
                    
                    inFrame_index_r <= inFrame_min_index_r;
                    botControllerState_r <= BOT_CTLR_IDLE;                    
                end 
                else begin 
                    inFrame_index_r <= inFrame_index_r + 1;  
                    botControllerState_r <= BOT_CTLR_CHECK_BUFFER_BOTS;                    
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
   */     
        //////////////////////
        // MOONBOT WALK SEQ  
        //////////////////////   
        if(walk_active_r) begin 
            bot_arr_seq_counter_r[inFrame_index_r] <= bot_arr_seq_counter_r[inFrame_index_r] + 1;
            case (bot_arr_walk_st_r[inFrame_index_r])
                WALKING_LEFT    : begin                    
                    if(bot_arr_x_increment_r[inFrame_index_r] > 0) begin
                        bot_arr_walk_st_r[inFrame_index_r]          <= WALKING_LEFT;
                        bot_arr_dir_r[inFrame_index_r]          <= BOT_DIR_LEFT; 
                        bot_arr_abs_x_r[inFrame_index_r]        <= bot_arr_abs_x_r[inFrame_index_r] - BOT_WALK_INC;
                        bot_arr_x_increment_r[inFrame_index_r]  <= bot_arr_x_increment_r[inFrame_index_r] - BOT_WALK_INC;
                    end
                    else begin
                        bot_arr_dir_r[inFrame_index_r]          <= BOT_DIR_RIGHT;  
                        bot_arr_walk_st_r[inFrame_index_r]          <= WALKING_RIGHT;                        
                    end
                    
                end 
                WALKING_RIGHT   : begin 
                    if(bot_arr_x_increment_r[inFrame_index_r] == 126) begin
                        bot_arr_dir_r[inFrame_index_r]          <= BOT_DIR_LEFT; 
                        bot_arr_walk_st_r[inFrame_index_r]          <= WALKING_LEFT;
                    end
                    else begin
                        bot_arr_walk_st_r[inFrame_index_r]          <= WALKING_RIGHT;
                        bot_arr_dir_r[inFrame_index_r]          <= BOT_DIR_RIGHT;     
                        bot_arr_abs_x_r[inFrame_index_r]        <= bot_arr_abs_x_r[inFrame_index_r] + BOT_WALK_INC;
                        bot_arr_x_increment_r[inFrame_index_r]  <= bot_arr_x_increment_r[inFrame_index_r] + BOT_WALK_INC;                        
                    end                
                end 
                default         : begin 
                    bot_arr_walk_st_r[inFrame_index_r]              <= bot_arr_walk_st_r[inFrame_index_r];
                end 
            endcase 
            walk_active_r <= FALSE;
        end 
    end 
end     

/*
wire[5:0] bot_col_r;//[MAX_BOTS_PER_FRAME-1:0];
wire[8:0] bot_row_r,//[MAX_BOTS_PER_FRAME-1:0], 
         bot_offset_r[MAX_BOTS_PER_FRAME-1:0];           
          
           
wire [MAX_BOTS_PER_FRAME-1:0]moonBot_active_r;           
reg[14:0] moonBot_addr_e_w, moonBot_addr_o_w;
wire[11:0] moonBot_color_e, moonBot_color_o;

assign bot_col_r = pix_x - bot_arr_local_x_w[inFrameBots_ID_r[inFrame_max_index_r-1]];
assign bot_row_r = pix_y - bot_arr_y_r[inFrameBots_ID_r[inFrame_max_index_r-1]]; //+ laser_offset_w[i];

assign moonBot_active_r[0] = (inFrameBots_r[inFrame_max_index_r-1] == TRUE) &&
                                ((pix_x >= bot_arr_local_x_w[inFrameBots_ID_r[inFrame_max_index_r-1]]) && (pix_x < (bot_arr_local_x_w[inFrameBots_ID_r[inFrame_max_index_r-1]] + MBOT_XY)) &&
                                (pix_y >= bot_arr_y_r[inFrameBots_ID_r[inFrame_max_index_r-1]]) && (pix_y < (bot_arr_y_r[inFrameBots_ID_r[inFrame_max_index_r-1]] + MBOT_XY))); 


assign color_o = moonBot_active_r[inFrameBots_ID_r[inFrame_max_index_r-1]] ? moonBot_color_e : BLACK;
*/

// get local x-coordinates for bots in frame 

//genvar gen_i;

//generate 
//    for (gen_i = 0; gen_i < MAX_BOTS_PER_FRAME; gen_i = gen_i + 1) begin : LOCAL_XY_LOOP
//        assign bot_arr_local_x_w[gen_i] =  bot_arr_abs_x_r[inFrame_min_index_r + gen_i] - abs_x0_curr_i;  
//        //assign bot_arr_local_y_w[gen_i] =  bot_arr_y_r[inFrame_min_index_r + gen_i] ;  
//    end 
//endgenerate



always @ (posedge clk_i) begin  
    abs_x_r <= pix_x + abs_x0_curr_i;    
    if(rst_i) begin 
        for (i = 0; i < MAX_BOTS_PER_FRAME - 1; i = i + 1) begin
            bot_col_r[i]          <= 0;
            bot_row_r[i]          <= 0;    
        end     
        moonBot_active_r   <= FALSE;
    end 
    else begin 
        // EVENS 
        for (i = 0; i < MAX_BOTS_PER_FRAME-1; i = i + 2) begin : EVEN_BLOCK
            if(((abs_x_r >= bot_arr_abs_x_r[inFrame_min_index_r + i]) && (abs_x_r < (bot_arr_abs_x_r[inFrame_min_index_r + i] + MBOT_XY))) &&
            (pix_y >= bot_arr_y_r[inFrame_min_index_r + i]) && (pix_y < (bot_arr_y_r[inFrame_min_index_r + i] + MBOT_XY))) begin
                bot_col_r[i]          <= abs_x_r - bot_arr_abs_x_r[inFrame_min_index_r + i];
                bot_row_r[i]          <= pix_y - bot_arr_y_r[inFrame_min_index_r + i];
                moonBot_active_r[i]   <= TRUE;

            end 
            else begin 
                bot_col_r[i]          <= 0;
                bot_row_r[i]          <= 0;        
                moonBot_active_r[i]   <= FALSE;

            end     
                
        end 
             
        // ODDS 
        for (i = 1; i < MAX_BOTS_PER_FRAME; i = i + 2) begin : ODD_BLOCK
            if(((abs_x_r >= bot_arr_abs_x_r[inFrame_min_index_r + i]) && (abs_x_r < (bot_arr_abs_x_r[inFrame_min_index_r + i] + MBOT_XY))) &&
            (pix_y >= bot_arr_y_r[inFrame_min_index_r + i]) && (pix_y < (bot_arr_y_r[inFrame_min_index_r + i] + MBOT_XY))) begin
                bot_col_r[i]          <= abs_x_r - bot_arr_abs_x_r[inFrame_min_index_r + i];
                bot_row_r[i]          <= pix_y - bot_arr_y_r[inFrame_min_index_r + i];
                moonBot_active_r[i]   <= TRUE;

            end    
            else begin 
                bot_col_r[i]          <= 0;
                bot_row_r[i]          <= 0;               
                moonBot_active_r[i]   <= FALSE;

            end    
        end    
    end

end  

// SELECT ACTIVE BOT TO DISPLAY - START WITH LOWEST INDEX FIRST 
always @(*) begin


    
    if(moonBot_active_r[0]) begin 
        bot_col_mux_e_r  <= bot_col_r[0];
        bot_row_mux_e_r  <= bot_row_r[0];   
        inFrame_botID_e_r    <= inFrame_min_index_r;        
    end      
    else if(moonBot_active_r[2]) begin 
        bot_col_mux_e_r  <= bot_col_r[2];
        bot_row_mux_e_r  <= bot_row_r[2];  
        inFrame_botID_e_r    <= inFrame_min_index_r + 2;        
    end  
    else if(moonBot_active_r[4]) begin 
        bot_col_mux_e_r  <= bot_col_r[4];
        bot_row_mux_e_r  <= bot_row_r[4];      
        inFrame_botID_e_r    <= inFrame_min_index_r + 4; 
    end
    else if(moonBot_active_r[6]) begin 
        bot_col_mux_e_r  <= bot_col_r[6];
        bot_row_mux_e_r  <= bot_row_r[6];      
        inFrame_botID_e_r    <= inFrame_min_index_r + 6;         
    end    
    else begin 
        bot_col_mux_e_r <= 0;   
        bot_row_mux_e_r <= 0;    
        inFrame_botID_e_r    <= 0; 
    end 
    
    if(moonBot_active_r[1]) begin
        bot_col_mux_o_r  <= bot_col_r[1];
        bot_row_mux_o_r  <= bot_row_r[1];     
        inFrame_botID_o_r    <= inFrame_min_index_r + 1;
    end
    else if(moonBot_active_r[3]) begin
        bot_col_mux_o_r  <= bot_col_r[3];
        bot_row_mux_o_r  <= bot_row_r[3];     
        inFrame_botID_o_r    <= inFrame_min_index_r + 3;
    end
    else if(moonBot_active_r[5]) begin
        bot_col_mux_o_r  <= bot_col_r[5];
        bot_row_mux_o_r  <= bot_row_r[5];     
        inFrame_botID_o_r    <= inFrame_min_index_r + 5;
    end
    else if(moonBot_active_r[7]) begin
        bot_col_mux_o_r  <= bot_col_r[7];
        bot_row_mux_o_r  <= bot_row_r[7];     
        inFrame_botID_o_r    <= inFrame_min_index_r + 7;
    end    
    else begin 
        bot_col_mux_o_r <= 0;
        bot_row_mux_o_r <= 0;       
        inFrame_botID_o_r    <= 0;
    end 


end 

assign bot_offset_e_w = bot_arr_process_st_r[inFrame_botID_e_r] == BOT_SEQ_DEAD ? BOT_DEAD_OFFSET : 
                       (bot_arr_process_st_r[inFrame_botID_e_r] == BOT_SEQ_WALK) && (bot_arr_seq_counter_r[inFrame_botID_e_r] < 8)    ? BOT_WALK_OFFSET_R1 : 
                       (bot_arr_process_st_r[inFrame_botID_e_r] == BOT_SEQ_WALK) && (bot_arr_seq_counter_r[inFrame_botID_e_r] < 16)   ? BOT_WALK_OFFSET_L2 :
                       (bot_arr_process_st_r[inFrame_botID_e_r] == BOT_SEQ_WALK) && (bot_arr_seq_counter_r[inFrame_botID_e_r] < 24)   ? BOT_WALK_OFFSET_R2 : BOT_WALK_OFFSET_L1;
                       
assign bot_offset_o_w = bot_arr_process_st_r[inFrame_botID_o_r] == BOT_SEQ_DEAD ? BOT_DEAD_OFFSET : 
                       (bot_arr_process_st_r[inFrame_botID_o_r] == BOT_SEQ_WALK) && (bot_arr_seq_counter_r[inFrame_botID_o_r] < 8)    ? BOT_WALK_OFFSET_R1 : 
                       (bot_arr_process_st_r[inFrame_botID_o_r] == BOT_SEQ_WALK) && (bot_arr_seq_counter_r[inFrame_botID_o_r] < 16)   ? BOT_WALK_OFFSET_L2 :
                       (bot_arr_process_st_r[inFrame_botID_o_r] == BOT_SEQ_WALK) && (bot_arr_seq_counter_r[inFrame_botID_o_r] < 24)   ? BOT_WALK_OFFSET_R2 : BOT_WALK_OFFSET_L1;


assign moonBot_addr_e_w = bot_arr_dir_r[inFrame_botID_e_r] == BOT_DIR_LEFT ? {bot_row_mux_e_r + bot_offset_e_w, bot_col_mux_e_r} : 
                                                                           {bot_row_mux_e_r + bot_offset_e_w, ~bot_col_mux_e_r};
assign moonBot_addr_o_w = bot_arr_dir_r[inFrame_botID_o_r] == BOT_DIR_LEFT ? {bot_row_mux_o_r + bot_offset_o_w, bot_col_mux_o_r} :
                                                                           {bot_row_mux_o_r + bot_offset_o_w, ~bot_col_mux_o_r};

assign moonROM_busy_o = moonROM_busy_r;
assign moonROM_addr_o = bRAM_load_addr_r[MAP_MEM_SIZE-1:0];
assign moonbotActive_o = (|(moonBot_active_r & EVEN_MASK) && (moonBot_color_e != GRN)) || (|(moonBot_active_r & ODD_MASK) && (moonBot_color_o != GRN));

// DEBUG
assign test_o = {inFrame_max_index_r[3:0], inFrame_min_index_r[3:0]};
//assign botaddr0 = bot_arr_abs_x_r[0][11:0];	
endmodule