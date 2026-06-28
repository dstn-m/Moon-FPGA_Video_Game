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
    input [MAP_X_ABS_BITS-1:0]abs_x_max_curr_i, abs_x0_curr_i, 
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

//////////////////////
// BOT PARAMS 
//////////////////////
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
           BOT_RAM_LOAD_DONE            = 4'b0111;
           
localparam BOT_CTLR_INIT_LOAD           = 4'b0000,
           BOT_CTLR_IDLE                = 4'b0001,
           BOT_CTLR_SCAN_RAM            = 4'b0010,
           //BOT_CTLR_CHECK_BOT_RIGHT     = 4'b0010,
           //BOT_CTLR_CHECK_BOT_LEFT      = 4'b0011,
           BOT_CTLR_CHECK_BUFFER_BOTS   = 4'b0100,
           BOT_CTLR_CHECK_DAMAGE        = 4'b0101,
           BOT_CTLR_CHECK_PROCESS       = 4'b0110,
           BOT_CTLR_PROCESS_WALK        = 4'b0111, 
           BOT_CTLR_PROCESS_ATTACK      = 4'b1000,
           BOT_CTLR_PROCESS_DYING       = 4'b1001,
           BOT_CTLR_PROCESS_DEAD        = 4'b1010,
           BOT_CTLR_PROCESS_DONE        = 4'b1011,
           BOT_CTLR_REG_UPDATE          = 4'b1100;

localparam RAM_READ_EN                  = 2'b00,
           RAM_READ_RAM                 = 2'b01,
           RAM_READ_DONE                = 2'b10;
localparam WALKING_LEFT                 = 1'b0,
           WALKING_RIGHT                = 1'b1;
        
localparam BOT_AIM                      = 2'b00,
           BOT_FIRE                     = 2'b01,
           BOT_WAIT                     = 2'b10;
           
localparam BOT_SEQ_WALK                 = 2'b10,
           BOT_SEQ_ATTACK               = 2'b01,
           BOT_SEQ_DEAD                 = 2'b00,
           BOT_SEQ_DYING                = 2'b11;
           
localparam BOT_DIR_LEFT                 = 1,
           BOT_DIR_RIGHT                = 0;
localparam BOT_WALK_INC                 = 1;          
           
localparam BOT_ATTACK_X_THRESH  = COL_WIDTH*4; 
localparam BOT_ATTACK_SEQ_CNT   = 3;

localparam CRIT_HITS                    = 2;   
localparam AIM_BIT                      = 10;

localparam BOT_WALK_OFFSET_R1 = 0,
           BOT_WALK_OFFSET_R2 = 64,
           BOT_WALK_OFFSET_L1 = 128,
           BOT_WALK_OFFSET_L2 = 192,
           BOT_DEAD_OFFSET    = 256;

//////////////////////
reg [MAX_BOT_CNT_BITS-1:0]  bot_arr_count_r     = 0;                         // track the number of robots in the map   
reg [MAX_BOT_CNT_BITS-1:0]  inFrame_max_index_r = 0,
                            inFrame_min_index_r = 0;                             // track bots encountered during gameplay
reg [MAX_BOT_CNT_BITS-1:0]  inFrame_index_r     = 0;
reg [MAX_BOTS_PER_FRAME-1:0]inFrame_botID_e_r, 
                            inFrame_botID_o_r;
// INITIAL RAM LOADING REGS                             
reg                         moonROM_busy_r      = TRUE,                 // set flag to true while scanning map rom for bots 
                            bRAM_load_bot_r     = FALSE;                // flag = true if bot is read in rom address
reg                  [10:0] bRAM_y_level_r      = 0;
reg       [RAM_ST_BITS-1:0] bRAM_load_st_r      = BOT_RAM_INIT_ADDR;    // state register for loading the bot_arr
reg    [MAP_X_ABS_BITS-1:0] bRAM_load_addr_r    = 0;                    // counter for indexing through the map ROM
reg       [BOT_ST_BITS-1:0] botControllerState_r= BOT_CTLR_INIT_LOAD;   // bot controller states
//////////////////////
reg [MAP_X_ABS_BITS-1:0] abs_player_x_r;
reg [MAP_X_ABS_BITS-1:0] abs_x_r;
//////////////////////
// BOT RAM REGS 
reg                 [1:0] bot_arr_scan_st_r = RAM_READ_EN;
reg[MAX_BOT_CNT_BITS-1:0] bot_arr_addr_r = 0;
reg    [BOT_SEQ_BITS-1:0] bot_arr_process_st_r  [0:MAX_BOT_CNT - 1];        // bot seq status 1 = attack, 2 = walking, 0 = dead 
reg  [MAP_X_ABS_BITS-1:0] bot_arr_abs_x_r       [0:MAX_BOT_CNT - 1];        // bot absolute x coordinate 
reg                 [6:0] bot_arr_x_increment_r [0:MAX_BOT_CNT - 1];   
reg                [10:0] bot_arr_y_r           [0:MAX_BOT_CNT - 1];        // bot y coordinate
reg                       bot_arr_dir_r         [0:MAX_BOT_CNT - 1];        // bot direction 
reg                 [4:0] bot_arr_seq_counter_r [0:MAX_BOT_CNT - 1];        // counter for animating action sequences - attack/walking                          
reg  [ATTACK_ST_BITS-1:0] bot_arr_attack_st_r   [0:MAX_BOT_CNT - 1];        // bot attack states 
reg                       bot_arr_walk_st_r     [0:MAX_BOT_CNT - 1];        // bot walking states 
reg       [CRIT_HITS-1:0] bot_arr_damage_r      [0:MAX_BOT_CNT - 1];
//////////////////////
// BOT BUFFER REGS 
reg[MAX_BOTS_PER_FRAME-1:0] bot_buff_index_r = 0,
                            buff_bots_loaded_r = 0;
reg  [MAX_BOT_CNT_BITS-1:0] bot_buff_ID_r             [0:MAX_BOTS_PER_FRAME - 1];
reg                   [1:0] bot_buff_process_st_r     [0:MAX_BOTS_PER_FRAME - 1]; 
reg    [MAP_X_ABS_BITS-1:0] bot_buff_abs_x_r          [0:MAX_BOTS_PER_FRAME - 1];        // bot absolute x coordinate 
reg                   [6:0] bot_buff_x_increment_r    [0:MAX_BOTS_PER_FRAME - 1];   
reg                  [10:0] bot_buff_y_r              [0:MAX_BOTS_PER_FRAME - 1];        // bot y coordinate      
reg                         bot_buff_dir_r            [0:MAX_BOTS_PER_FRAME - 1];
reg                   [4:0] bot_buff_seq_counter_r    [0:MAX_BOTS_PER_FRAME - 1];     
reg    [ATTACK_ST_BITS-1:0] bot_buff_attack_st_r      [0:MAX_BOTS_PER_FRAME - 1];        // bot attack states 
reg                         bot_buff_walk_st_r        [0:MAX_BOTS_PER_FRAME - 1];        // bot walking states 
reg         [CRIT_HITS-1:0] bot_buff_damage_r         [0:MAX_BOTS_PER_FRAME - 1]; 
// TEMP REGISTERS           
reg[ATTACK_ST_BITS-1:0] temp_attack_st_r;                               // bot attack states 
reg temp_walk_st_r;                                                     // bot walking states 

reg [MAP_X_ABS_BITS-1:0]temp_abs_x_r;
reg walk_active_r = FALSE, 
    attack_active_r = FALSE;


//////////////////////////////////////////////////////////////////////
// ROMS 
///////////////////////////////////
reg[5:0] bot_col_r[0:MAX_BOTS_PER_FRAME-1], 
         bot_col_mux_e_r,
         bot_col_mux_o_r;
reg[8:0] bot_row_r[0:MAX_BOTS_PER_FRAME-1], 
         bot_row_mux_e_r,
         bot_row_mux_o_r;
wire[8:0]bot_offset_e_w, bot_offset_o_w;           
          
           
reg [MAX_BOTS_PER_FRAME-1:0]moonBot_active_r = 0;           
wire[14:0] moonBot_addr_e_w, moonBot_addr_o_w;
reg [11:0]color_flash_bits_r = 0;
wire[11:0] moonBot_color_e, moonBot_color_o;
reg [11:0]color_r;

// PROCESS THE BOT ROM COLOR OUTPUT
always @(posedge clk_i) begin 
    
    if(|(moonBot_active_r & EVEN_MASK) &&  moonBot_color_e != GRN) begin
        if(bot_buff_process_st_r[inFrame_botID_e_r] == BOT_SEQ_ATTACK)
            color_r <= moonBot_color_e + color_flash_bits_r;
        else
            color_r <= moonBot_color_e;
    end
    else if (|(moonBot_active_r & ODD_MASK) &&  moonBot_color_o != GRN) begin 
        if(bot_buff_process_st_r[inFrame_botID_o_r] == BOT_SEQ_ATTACK) 
            color_r <= moonBot_color_o + color_flash_bits_r;
        else
            color_r <= moonBot_color_o;
    end     
    else 
        color_r <= GRN;       
end 

assign color_o = color_r;
///////////////////////////////////
// utilize two roms to allow overlapping bots - one rom for even indices and one for odd
moonbot_rom BOT_ROM_E (.clk_i(clk_i), .addr(moonBot_addr_e_w), .color_o(moonBot_color_e));
moonbot_rom BOT_ROM_O (.clk_i(clk_i), .addr(moonBot_addr_o_w), .color_o(moonBot_color_o));
//////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////


reg botRAM_we = FALSE, 
    botRAM_re = FALSE, 
    botRAM_data_read_valid_r, 
    botRAM_data_write_done_r;

// BOT RAM READ / WRITE REGISTERS 
reg [MAX_BOT_CNT_BITS-1:0] botRAM_read_addr_r  = 0,
                           botRAM_write_addr_r = 0;
reg     [BOT_SEQ_BITS-1:0] bot_data_process_st_r, 
                           bot_data_process_st_wr;      
reg   [MAP_X_ABS_BITS-1:0] bot_data_abs_x_r, 
                           bot_data_abs_x_wr;       
reg                  [6:0] bot_data_x_increment_r, 
                           bot_data_x_increment_wr; 
reg                 [10:0] bot_data_y_r, 
                           bot_data_y_wr;           
reg                        bot_data_dir_r, 
                           bot_data_dir_wr;         
reg                  [4:0] bot_data_seq_counter_r, 
                           bot_data_seq_counter_wr; 
reg   [ATTACK_ST_BITS-1:0] bot_data_attack_st_r, 
                           bot_data_attack_st_wr;   
reg                        bot_data_walk_st_r,  
                           bot_data_walk_st_wr;     
reg        [CRIT_HITS-1:0] bot_data_damage_r, 
                           bot_data_damage_wr;      
// BOT RAM WRITE 
always @ (posedge clk_i) begin
    if(botRAM_we & ~botRAM_re) begin
        botRAM_data_write_done_r                    <= TRUE;
        bot_arr_process_st_r [botRAM_write_addr_r]  <= bot_data_process_st_wr   ;
        bot_arr_abs_x_r      [botRAM_write_addr_r]  <= bot_data_abs_x_wr        ;
        bot_arr_x_increment_r[botRAM_write_addr_r]  <= bot_data_x_increment_wr  ;
        bot_arr_y_r          [botRAM_write_addr_r]  <= bot_data_y_wr            ;
        bot_arr_dir_r        [botRAM_write_addr_r]  <= bot_data_dir_wr          ;
        bot_arr_seq_counter_r[botRAM_write_addr_r]  <= bot_data_seq_counter_wr  ;
        bot_arr_attack_st_r  [botRAM_write_addr_r]  <= bot_data_attack_st_wr    ;
        bot_arr_walk_st_r    [botRAM_write_addr_r]  <= bot_data_walk_st_wr      ;
        bot_arr_damage_r     [botRAM_write_addr_r]  <= bot_data_damage_wr       ;
    end 
    else 
        botRAM_data_write_done_r                    <= FALSE;    
        
    botRAM_data_read_valid_r<= TRUE;
    bot_data_process_st_r   <= bot_arr_process_st_r  [botRAM_read_addr_r];
    bot_data_abs_x_r        <= bot_arr_abs_x_r       [botRAM_read_addr_r];
    bot_data_x_increment_r  <= bot_arr_x_increment_r [botRAM_read_addr_r];
    bot_data_y_r            <= bot_arr_y_r           [botRAM_read_addr_r];
    bot_data_dir_r          <= bot_arr_dir_r         [botRAM_read_addr_r];
    bot_data_seq_counter_r  <= bot_arr_seq_counter_r [botRAM_read_addr_r];
    bot_data_attack_st_r    <= bot_arr_attack_st_r   [botRAM_read_addr_r];
    bot_data_walk_st_r      <= bot_arr_walk_st_r     [botRAM_read_addr_r];
    bot_data_damage_r       <= bot_arr_damage_r      [botRAM_read_addr_r];          
end 

// BOT RAM READ 
//always @ (posedge clk_i) begin
//    if(botRAM_re & ~ botRAM_we) begin
//        botRAM_data_read_valid_r<= TRUE;
//        bot_data_process_st_r   <= bot_arr_process_st_r  [botRAM_read_addr_r];
//        bot_data_abs_x_r        <= bot_arr_abs_x_r       [botRAM_read_addr_r];
//        bot_data_x_increment_r  <= bot_arr_x_increment_r [botRAM_read_addr_r];
//        bot_data_y_r            <= bot_arr_y_r           [botRAM_read_addr_r];
//        bot_data_dir_r          <= bot_arr_dir_r         [botRAM_read_addr_r];
//        bot_data_seq_counter_r  <= bot_arr_seq_counter_r [botRAM_read_addr_r];
//        bot_data_attack_st_r    <= bot_arr_attack_st_r   [botRAM_read_addr_r];
//        bot_data_walk_st_r      <= bot_arr_walk_st_r     [botRAM_read_addr_r];
//        bot_data_damage_r       <= bot_arr_damage_r      [botRAM_read_addr_r];                 
//    end 
//    else 
//        botRAM_data_read_valid_r<= FALSE;
//end


integer i;
initial begin 
    for (i = 0; i < MAX_BOTS_PER_FRAME - 1; i = i + 1) begin
        bot_col_r[i]          <= 0;
        bot_row_r[i]          <= 0;    
    end 
    /*
    for (i = 0; i < MAX_BOT_CNT; i = i + 1) begin
        bot_arr_process_st_r[i]                 <= BOT_SEQ_WALK;
        bot_arr_walk_st_r[i]                    <= WALKING_LEFT;
        bot_arr_attack_st_r[i]                  <= BOT_AIM;
        bot_arr_seq_counter_r[i]                <= 0;
        bot_arr_dir_r[i]                        <= BOT_DIR_LEFT;                                     
        bot_arr_abs_x_r[i]                      <= 0;
        bot_arr_y_r[i]                          <= MAX_Y_CNT;
        bot_arr_x_increment_r[i]                <= MBOT_XY;
        //bot_arr_frame_status_r[i]               <= FALSE;  
        bot_arr_damage_r[i]                     <= 0;
    end    
    */
end  
// LOAD bot_arr REGISTERS AT STARTUP
always @ (posedge clk_i) begin 
    if(rst_i) begin
        // reload bot_arr 
        bRAM_load_bot_r         <= FALSE;
		bRAM_load_st_r          <= BOT_RAM_INIT_ADDR;
        bRAM_load_addr_r        <= 0;
        moonROM_busy_r          <= TRUE;     
        bot_arr_count_r          <= 0;
        //for (i = 0; i < MAX_BOT_CNT; i = i + 1) begin
        //    bot_arr_process_st_r[i]                 <= BOT_SEQ_WALK;
        //    bot_arr_walk_st_r[i]                    <= WALKING_LEFT;
        //    bot_arr_attack_st_r[i]                  <= BOT_AIM;
        //    bot_arr_seq_counter_r[i]                <= 0;
        //    bot_arr_dir_r[i]                        <= BOT_DIR_LEFT;                                     
        //    bot_arr_abs_x_r[i]                      <= 0;
        //    bot_arr_y_r[i]                          <= MAX_Y_CNT;
        //    bot_arr_x_increment_r[i]                <= MBOT_XY;
        //    //bot_arr_frame_status_r[i]               <= FALSE;  
        //    bot_arr_damage_r[i]                     <= 0;
        //end 

    end
    else begin
        //if (bRAM_load_bot_r)
        //    bot_arr_count_r <= bot_arr_count_r + 1;
        //else 
        //    bot_arr_count_r <= bot_arr_count_r;
            
        //bRAM_load_bot_r <= FALSE;    
        //////////////////////
        // LOAD THE RAM 
        //////////////////////
        case(bRAM_load_st_r)
            BOT_RAM_INIT_ADDR  : begin 
                moonROM_busy_r   <= TRUE;
                bRAM_load_addr_r <= 0;
                
                bRAM_load_st_r  <= BOT_RAM_GET_DATA_0;//BOT_RAM_BUF_CYCLE;
            end 
            BOT_RAM_GET_DATA_0 : begin 
                if(mapROM_current_bytes_i[0]) begin 
                    bRAM_y_level_r  <= LEVEL0 - BOT_Y_OFFSET;
                    if(botRAM_data_write_done_r) begin 
                        bRAM_load_st_r  <= BOT_RAM_GET_DATA_1;   
                        bot_arr_count_r <= bot_arr_count_r + 1;   
                        bRAM_load_bot_r <= FALSE;                        
                    end 
                    else begin 
                        bRAM_load_bot_r <= TRUE;
                        bRAM_load_st_r  <= BOT_RAM_GET_DATA_0;     
                    end                         
                    //bot_arr_process_st_r[bot_arr_count_r]                 <= BOT_SEQ_WALK;
                    //bot_arr_walk_st_r[bot_arr_count_r]                    <= WALKING_LEFT;
                    //bot_arr_attack_st_r[bot_arr_count_r]                  <= BOT_AIM;
                    //bot_arr_seq_counter_r[bot_arr_count_r]                <= 0;
                    //bot_arr_dir_r[bot_arr_count_r]                        <= BOT_DIR_LEFT;                                     
                    //bot_arr_abs_x_r[bot_arr_count_r]                      <= bRAM_load_addr_r << 6;//COL_WIDTH * bRAM_load_addr_r;
                    //bot_arr_y_r[bot_arr_count_r]                          <= LEVEL0 - BOT_Y_OFFSET;
                    //bot_arr_x_increment_r[bot_arr_count_r]                <= MBOT_XY;
                    ////bot_arr_frame_status_r[bot_arr_count_r]               <= FALSE;                   
                    //bot_arr_damage_r[bot_arr_count_r]                     <= 0;
                end 
                else 
                    bRAM_load_st_r <= BOT_RAM_GET_DATA_1;
            end 
            BOT_RAM_GET_DATA_1 : begin 
                if(mapROM_current_bytes_i[1]) begin 
                    bRAM_y_level_r  <= LEVEL1 - BOT_Y_OFFSET;
                    if(botRAM_data_write_done_r) begin 
                        bRAM_load_st_r <= BOT_RAM_GET_DATA_2;  
                        bot_arr_count_r <= bot_arr_count_r + 1;
                        bRAM_load_bot_r <= FALSE;
                    end 
                    else begin 
                        bRAM_load_bot_r <= TRUE;
                        bRAM_load_st_r <= BOT_RAM_GET_DATA_1;  
                    end
                    //bot_arr_process_st_r[bot_arr_count_r]                 <= BOT_SEQ_WALK;
                    //bot_arr_walk_st_r[bot_arr_count_r]                    <= WALKING_LEFT;
                    //bot_arr_attack_st_r[bot_arr_count_r]                  <= BOT_AIM;
                    //bot_arr_seq_counter_r[bot_arr_count_r]                <= 0;
                    //bot_arr_dir_r[bot_arr_count_r]                        <= BOT_DIR_LEFT;                                                        
                    //bot_arr_abs_x_r[bot_arr_count_r]                      <= bRAM_load_addr_r << 6;//COL_WIDTH * bRAM_load_addr_r;
                    //bot_arr_y_r[bot_arr_count_r]                          <= LEVEL1 - BOT_Y_OFFSET;
                    //bot_arr_x_increment_r[bot_arr_count_r]                <= MBOT_XY;
                    ////bot_arr_frame_status_r[bot_arr_count_r]               <= FALSE;                    
                    //bot_arr_damage_r[bot_arr_count_r]                     <= 0;
                end 
                else 
                    bRAM_load_st_r <= BOT_RAM_GET_DATA_2;            
            
            end 
            BOT_RAM_GET_DATA_2 : begin 
                if(mapROM_current_bytes_i[2]) begin 
                    bRAM_y_level_r  <= LEVEL2 - BOT_Y_OFFSET;
                    if(botRAM_data_write_done_r) begin 
                        bRAM_load_st_r <= BOT_RAM_GET_DATA_3;                   
                        bot_arr_count_r <= bot_arr_count_r + 1;
                        bRAM_load_bot_r <= FALSE;
                    end 
                    else begin 
                        bRAM_load_bot_r <= TRUE;
                        bRAM_load_st_r <= BOT_RAM_GET_DATA_2;  
                    end 
                    //bot_arr_process_st_r[bot_arr_count_r]                 <= BOT_SEQ_WALK;
                    //bot_arr_walk_st_r[bot_arr_count_r]                    <= WALKING_LEFT;
                    //bot_arr_attack_st_r[bot_arr_count_r]                  <= BOT_AIM;
                    //bot_arr_seq_counter_r[bot_arr_count_r]                <= 0;
                    //bot_arr_dir_r[bot_arr_count_r]                        <= BOT_DIR_LEFT;                                                        
                    //bot_arr_abs_x_r[bot_arr_count_r]                      <= bRAM_load_addr_r << 6;//COL_WIDTH * bRAM_load_addr_r;
                    //bot_arr_y_r[bot_arr_count_r]                          <= LEVEL2 - BOT_Y_OFFSET;
                    //bot_arr_x_increment_r[bot_arr_count_r]                <= MBOT_XY;
                    ////bot_arr_frame_status_r[bot_arr_count_r]               <= FALSE;                   
                    //bot_arr_damage_r[bot_arr_count_r]                     <= 0;
                end 
                else 
                    bRAM_load_st_r <= BOT_RAM_GET_DATA_3;            
            
            end 
            BOT_RAM_GET_DATA_3 : begin 
                if(mapROM_current_bytes_i[3]) begin 
                    bRAM_y_level_r  <= LEVEL3 - BOT_Y_OFFSET;
                    if(botRAM_data_write_done_r) begin 
                        bRAM_load_st_r <= BOT_RAM_SET_ADDR;    
                        bot_arr_count_r <= bot_arr_count_r + 1;
                        bRAM_load_bot_r <= FALSE;
                    end                         
                    else begin 
                        bRAM_load_bot_r <= TRUE; 
                        bRAM_load_st_r <= BOT_RAM_GET_DATA_3;  
                    end    
                    //bot_arr_process_st_r[bot_arr_count_r]                 <= BOT_SEQ_WALK;
                    //bot_arr_walk_st_r[bot_arr_count_r]                    <= WALKING_LEFT;
                    //bot_arr_attack_st_r[bot_arr_count_r]                  <= BOT_AIM;
                    //bot_arr_seq_counter_r[bot_arr_count_r]                <= 0;
                    //bot_arr_dir_r[bot_arr_count_r]                        <= BOT_DIR_LEFT;                                                        
                    //bot_arr_abs_x_r[bot_arr_count_r]                      <= bRAM_load_addr_r << 6;//COL_WIDTH * bRAM_load_addr_r;
                    //bot_arr_y_r[bot_arr_count_r]                          <= LEVEL3 - BOT_Y_OFFSET;
                    //bot_arr_x_increment_r[bot_arr_count_r]                <= MBOT_XY;
                    ////bot_arr_frame_status_r[bot_arr_count_r]               <= FALSE;                    
                    //bot_arr_damage_r[bot_arr_count_r]                     <= 0;
                end 
                else 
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
            
                bRAM_load_st_r                          <= BOT_RAM_LOAD_DONE; 
                moonROM_busy_r                          <= FALSE;                
            end 
            //BOT_RAM_LOAD_IDLE  : begin 
            //    bRAM_load_st_r                          <= BOT_RAM_LOAD_IDLE;             
            //    moonROM_busy_r                          <= FALSE;
            //end 
            default: begin 
                bRAM_load_addr_r                        <= 0;
                bRAM_load_st_r                          <= BOT_RAM_INIT_ADDR;
                moonROM_busy_r                          <= TRUE;                                
            end 
        endcase 
    end        
end 

//////////////////////
// CONTROL THE MOONBOTS  
//////////////////////
always @ (posedge clk_i) begin 
    if(rst_i) begin
        botRAM_re               <= FALSE;
        botRAM_we               <= FALSE;
        botRAM_write_addr_r     <= 0;
        botRAM_read_addr_r      <= 0;
        
        botControllerState_r    <= BOT_CTLR_INIT_LOAD;           
        //inFrame_max_index_r     <= 0;//(MAX_BOTS_PER_FRAME-1); 
        //inFrame_min_index_r     <= 0;
        //inFrame_index_r         <= 0;
        bot_arr_scan_st_r       <= RAM_READ_EN;

        bot_buff_index_r        <= 0;
        attack_active_r         <= FALSE;
        walk_active_r           <= FALSE;
        
    end 
    else begin 
        // clear the ram enable bits 
        botRAM_re <= FALSE;
        botRAM_we <= FALSE;
                   
        case(botControllerState_r) 
            BOT_CTLR_INIT_LOAD       : begin 
            //// wait until RAM is loaded 
                if(bRAM_load_st_r == BOT_RAM_LOAD_DONE) begin
                    botControllerState_r <= BOT_CTLR_IDLE;
                end 
                else begin 
                    botControllerState_r <= BOT_CTLR_INIT_LOAD; 
                    // load bot data into the RAM 
                    if(bRAM_load_bot_r) begin 
                        botRAM_we                   <= TRUE;
                        botRAM_write_addr_r         <= bot_arr_count_r;
                        bot_data_process_st_wr      <= BOT_SEQ_WALK;
                        bot_data_abs_x_wr           <= bRAM_load_addr_r << 6;
                        bot_data_x_increment_wr     <= MBOT_XY;             
                        bot_data_y_wr               <= bRAM_y_level_r;
                        bot_data_dir_wr             <= BOT_DIR_LEFT;
                        bot_data_seq_counter_wr     <= 0;
                        bot_data_attack_st_wr       <= BOT_AIM; 
                        bot_data_walk_st_wr         <= WALKING_LEFT;
                        bot_data_damage_wr          <= 0;               
                    end 
                    else
                        botRAM_we <= FALSE;                    
                end
            
            end 
            BOT_CTLR_IDLE            : begin 
            //// wait for next frome
                if(frameRefresh_i) begin
                    botControllerState_r    <= BOT_CTLR_SCAN_RAM;//BOT_CTLR_CHECK_BOT_RIGHT;
                    bot_arr_scan_st_r       <= RAM_READ_EN;
                    bot_buff_index_r        <= 0;
                    botRAM_read_addr_r      <= 0;
                end 
                else begin 
                    botControllerState_r <= BOT_CTLR_IDLE;                 
                end                     
            end 
            BOT_CTLR_SCAN_RAM       : begin
            // scan the ram for bots in visible frame 
                botControllerState_r <= BOT_CTLR_SCAN_RAM;                
                case(bot_arr_scan_st_r)
                    RAM_READ_EN : begin 
                        botRAM_re           <= TRUE; 
                        bot_arr_scan_st_r   <= RAM_READ_RAM;                   
                    end                    
                    RAM_READ_RAM : begin 
                        if(botRAM_data_read_valid_r) begin 
                            botRAM_re   <= FALSE;
                            // check if bot in frame 
                            if(((bot_data_abs_x_r + MBOT_XY) >= abs_x0_curr_i) && 
                                (bot_data_abs_x_r <= abs_x_max_curr_i)) begin
                                bot_buff_ID_r[bot_buff_index_r]            <= botRAM_read_addr_r;     
                                bot_buff_process_st_r[bot_buff_index_r]    <= bot_data_process_st_r;                                
                                bot_buff_abs_x_r[bot_buff_index_r]         <= bot_data_abs_x_r;        
                                bot_buff_x_increment_r[bot_buff_index_r]   <= bot_data_x_increment_r;    
                                bot_buff_y_r[bot_buff_index_r]             <= bot_data_y_r;              
                                bot_buff_dir_r[bot_buff_index_r]           <= bot_data_dir_r;            
                                bot_buff_seq_counter_r[bot_buff_index_r]   <= bot_data_seq_counter_r;    
                                bot_buff_attack_st_r[bot_buff_index_r]     <= bot_data_attack_st_r;                                 
                                bot_buff_walk_st_r[bot_buff_index_r]       <= bot_data_walk_st_r;                                       
                                bot_buff_damage_r[bot_buff_index_r]        <= bot_data_damage_r; 

                                bot_buff_index_r <= bot_buff_index_r + 1;
                            end

                            if((botRAM_read_addr_r == bot_arr_count_r) || (bot_buff_index_r == MAX_BOTS_PER_FRAME - 1)) begin                         
                                botRAM_read_addr_r  <= 0; 
                                buff_bots_loaded_r  <= bot_buff_index_r;
                                bot_arr_scan_st_r   <= RAM_READ_DONE;
                            end
                            else begin 
                                botRAM_read_addr_r  <= botRAM_read_addr_r + 1;
                                bot_arr_scan_st_r   <= RAM_READ_EN;
                            end                        
                        
                        end 
                    end 
                    
                    RAM_READ_DONE : begin 
                        botControllerState_r    <= BOT_CTLR_CHECK_BUFFER_BOTS;
                        bot_arr_scan_st_r       <= RAM_READ_DONE;
                        bot_buff_index_r        <= 0;
                    end 
                    
                    default : begin
                        botRAM_read_addr_r  <= 0;
                        bot_arr_scan_st_r   <= RAM_READ_EN;
                        botRAM_re           <= FALSE;
                    end   
                endcase
            end 
            /*
            BOT_CTLR_CHECK_BOT_RIGHT    : begin
            //// check for active bots - if next bot is in frame, adjust bounds of buff  
                botControllerState_r <= BOT_CTLR_CHECK_BOT_RIGHT;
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
                    botControllerState_r <= BOT_CTLR_CHECK_BOT_LEFT;
                end    
                
            end 
            BOT_CTLR_CHECK_BOT_LEFT    : begin
            //// check for active bots - if next bot is in frame, adjust bounds of buff  
                botControllerState_r <= BOT_CTLR_CHECK_BOT_LEFT;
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
*/            
            BOT_CTLR_CHECK_BUFFER_BOTS : begin 
                // if bot is already dead or has achieved critical damage, next process = dead
                // set process reg to BOT_SEQ_DEAD
                if ((bot_buff_process_st_r[bot_buff_index_r] == BOT_SEQ_DEAD) ||  
                    (bot_buff_damage_r[bot_buff_index_r]     == CRIT_HITS)) begin 
                    
                    botControllerState_r <= BOT_CTLR_PROCESS_DEAD;
                end
                // check for attack conditions ... 
                else if (bot_buff_abs_x_r[bot_buff_index_r] > abs_player_x_r) begin    
                    // bot is to right of player 
                    if(bot_buff_abs_x_r[bot_buff_index_r] - abs_player_x_r <= BOT_ATTACK_X_THRESH) begin
                        // bot is within attack threshold 
                        //attack_active_r <= TRUE;                                            // activate attack sequence
                        bot_buff_dir_r[bot_buff_index_r]    <= BOT_DIR_LEFT;                   // face the player                         
                        botControllerState_r                <= BOT_CTLR_PROCESS_ATTACK;
                        if((bot_buff_seq_counter_r[bot_buff_index_r] > BOT_ATTACK_SEQ_CNT) && 
                           (bot_buff_attack_st_r[bot_buff_index_r] != BOT_WAIT)) begin        
                            bot_buff_seq_counter_r[bot_buff_index_r]        <= 0;           // prev seq counter was for walking sequence
                            bot_buff_attack_st_r[bot_buff_index_r]          <= BOT_AIM;     // start attack sequence with aim                            
                        end 
                    end                 
                    else begin 
                        attack_active_r         <= FALSE;                                   // activate attack sequency 
                        botControllerState_r    <= BOT_CTLR_PROCESS_WALK;                    
                        //walk_active_r           <= TRUE;
                    end 
                end 
 
                else if(bot_buff_abs_x_r[bot_buff_index_r] < abs_player_x_r) begin              // bot to left of player 
                    if (abs_player_x_r - bot_buff_abs_x_r[bot_buff_index_r] <= BOT_ATTACK_X_THRESH) begin
                        //attack_active_r                     <= TRUE;                            // activate attack sequency 
                        bot_buff_dir_r[bot_buff_index_r]    <= BOT_DIR_RIGHT;                   // face the player                        
                        botControllerState_r                <= BOT_CTLR_PROCESS_ATTACK;
                        if((bot_buff_seq_counter_r[bot_buff_index_r] > BOT_ATTACK_SEQ_CNT) && 
                           (bot_buff_attack_st_r[bot_buff_index_r] != BOT_WAIT)) begin       
                            bot_buff_seq_counter_r[bot_buff_index_r]        <= 0;               // prev seq counter was for walking sequence
                            bot_buff_attack_st_r[bot_buff_index_r]          <= BOT_AIM;         // start attack sequence with aim 
                        end 
                    end 
                    else begin 
                        attack_active_r         <= FALSE;                                       // activate attack sequency 
                        botControllerState_r    <= BOT_CTLR_PROCESS_WALK;                    
                        //walk_active_r           <= TRUE;
                    end
                end
                else begin 
                    // bot walking...
                    // clear attack sequence regs for next attack
                    attack_active_r <= FALSE; 
                    bot_buff_attack_st_r[bot_buff_index_r] <= BOT_AIM;
                    botControllerState_r <= BOT_CTLR_PROCESS_WALK; 
                    //walk_active_r        <= TRUE;
                    
                end
            /*
                //// check if bots in circ buff are still in frame 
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
                        // increment index to check next bot in buff 
                        else begin
                            inFrame_index_r                   <= inFrame_index_r + 1;
                            botControllerState_r              <= BOT_CTLR_CHECK_BUFFER_BOTS;
                        end                       
                    end 
            */    
            end 
            
            /*
            BOT_CTLR_CHECK_DAMAGE    : begin 
            //// check if current bot is damaged
                // if damage == crit, go to dead 
                if(bot_arr_damage_r[inFrame_index_r] == CRIT_HITS) begin 
                    botControllerState_r <= BOT_CTLR_PROCESS_DYING;                
                end 
                else 
                    botControllerState_r <= BOT_CTLR_CHECK_PROCESS;
            
            end 
            
            BOT_CTLR_CHECK_PROCESS     : begin 
            //// check for next state of bot
                if(bot_arr_process_st_r[inFrame_index_r] ==  BOT_SEQ_DEAD) begin
                    botControllerState_r <= BOT_CTLR_PROCESS_DONE;//BOT_CTLR_PROCESS_DEAD;
                
                end                
                else if (bot_arr_abs_x_r[inFrame_index_r] > abs_player_x_r) begin    // bot to right of player 
                    if(bot_arr_abs_x_r[inFrame_index_r] - abs_player_x_r <= BOT_ATTACK_X_THRESH) begin
                        attack_active_r <= TRUE;                                        // activate attack sequence
                        bot_arr_dir_r[inFrame_index_r] <= BOT_DIR_LEFT;             // face the player 
                        bot_arr_process_st_r[inFrame_index_r] <=  BOT_SEQ_ATTACK;   // attack mode
                        botControllerState_r <= BOT_CTLR_PROCESS_ATTACK;
                        if(bot_arr_seq_counter_r[inFrame_index_r] > BOT_ATTACK_SEQ_CNT && bot_arr_attack_st_r[inFrame_index_r] != BOT_WAIT) begin        
                            bot_arr_seq_counter_r[inFrame_index_r] <= 0;            // prev seq counter was for walking sequence
                            bot_arr_attack_st_r[inFrame_index_r] <= BOT_AIM;   // start attack sequence with aim                            
                        end 
                    end                 
                    else begin 
                        attack_active_r <= FALSE;                                        // activate attack sequency 
                        bot_arr_dir_r[inFrame_index_r] <= bot_arr_dir_r[inFrame_index_r];            // face the player 
                        bot_arr_process_st_r[inFrame_index_r] <=  BOT_SEQ_WALK;   // walk mode
                        botControllerState_r <= BOT_CTLR_PROCESS_WALK;                    
                        walk_active_r        <= TRUE;
                    end 
                end 
                // check for attack conditions 
                else if(bot_arr_abs_x_r[inFrame_index_r] < abs_player_x_r) begin    // bot to left of player 
                    if (abs_player_x_r - bot_arr_abs_x_r[inFrame_index_r] <= BOT_ATTACK_X_THRESH) begin
                        attack_active_r <= TRUE;                                        // activate attack sequency 
                        bot_arr_dir_r[inFrame_index_r] <= BOT_DIR_RIGHT;            // face the player 
                        bot_arr_process_st_r[inFrame_index_r] <=  BOT_SEQ_ATTACK;   // attack mode
                        botControllerState_r <= BOT_CTLR_PROCESS_ATTACK;
                        if(bot_arr_seq_counter_r[inFrame_index_r] > BOT_ATTACK_SEQ_CNT && bot_arr_attack_st_r[inFrame_index_r] != BOT_WAIT) begin       
                            bot_arr_seq_counter_r[inFrame_index_r] <= 0;            // prev seq counter was for walking sequence
                            bot_arr_attack_st_r[inFrame_index_r] <= BOT_AIM;   // start attack sequence with aim 
                        end 
                    end 
                    else begin 
                        attack_active_r <= FALSE;                                        // activate attack sequency 
                        bot_arr_dir_r[inFrame_index_r] <= bot_arr_dir_r[inFrame_index_r];            // face the player 
                        bot_arr_process_st_r[inFrame_index_r] <=  BOT_SEQ_WALK;   // walk mode
                        botControllerState_r <= BOT_CTLR_PROCESS_WALK;                    
                        walk_active_r        <= TRUE;
                    end 
                end                 
                else begin 
                    attack_active_r <= FALSE; 
                    botControllerState_r <= BOT_CTLR_PROCESS_WALK; 
                    walk_active_r        <= TRUE;
                    bot_arr_attack_st_r[inFrame_index_r] <= BOT_AIM;   // start attack sequence with aim                     
                    bot_arr_process_st_r[inFrame_index_r] <=  BOT_SEQ_WALK;   // walk mode
                end 
                
                
            end 
            */
            BOT_CTLR_PROCESS_WALK    : begin 
            //// bot is walking 
                bot_buff_process_st_r[bot_buff_index_r] <=  BOT_SEQ_WALK;         // walk mode        
                if(walk_active_r == FALSE) begin
                    botControllerState_r <= BOT_CTLR_PROCESS_DONE; 
                end                    
            end 
            BOT_CTLR_PROCESS_ATTACK  : begin 
            //// bot is attacking 
                //botControllerState_r <= BOT_CTLR_REG_UPDATE; 
                bot_buff_process_st_r[bot_buff_index_r] <=  BOT_SEQ_ATTACK;         // attack mode                
                if(attack_active_r == FALSE) begin
                    botControllerState_r <= BOT_CTLR_PROCESS_DONE; 
                end                
            end 
            BOT_CTLR_PROCESS_DYING   : begin
                //if(bot_arr_seq_counter_r[inFrame_index_r]
                //    bot_arr_seq_counter_r[inFrame_index_r] <= bot_arr_seq_counter_r[inFrame_index_r] + 1;
                //
                botControllerState_r <= BOT_CTLR_PROCESS_DONE;  
            end 
            
            BOT_CTLR_PROCESS_DEAD    : begin 
            //// bot is dead 
                bot_buff_process_st_r[bot_buff_index_r] <= BOT_SEQ_DEAD;
                botControllerState_r <= BOT_CTLR_PROCESS_DONE;            
            
            end 
            BOT_CTLR_PROCESS_DONE    : begin 
            //// sequence complete
                //botControllerState_r <= BOT_CTLR_REG_UPDATE;
                if(bot_buff_index_r == buff_bots_loaded_r - 1) begin                    
                    bot_buff_index_r <= 0;
                    botControllerState_r <= BOT_CTLR_REG_UPDATE;                    
                end 
                else begin 
                    bot_buff_index_r <= bot_buff_index_r + 1;  
                    botControllerState_r <= BOT_CTLR_CHECK_BUFFER_BOTS;                    
                end 
            end 
            BOT_CTLR_REG_UPDATE      : begin 
            //// update ram registers 
                /*     
                if(inFrame_index_r == inFrame_max_index_r) begin 
                    
                    inFrame_index_r <= inFrame_min_index_r;
                    botControllerState_r <= BOT_CTLR_IDLE;                    
                end 
                else begin 
                    inFrame_index_r <= inFrame_index_r + 1;  
                    botControllerState_r <= BOT_CTLR_CHECK_BUFFER_BOTS;                    
                end 
                */
                if(bot_buff_index_r == buff_bots_loaded_r) begin   
                // clear w en bit, go to idle 
                    //bot_buff_index_r            <= 0;                   
                    botRAM_we                   <= FALSE;
                    botControllerState_r        <= BOT_CTLR_IDLE; 
                end 
                else if (botRAM_we && botRAM_data_write_done_r) begin
                // clear w en bit, shift to next buff index 
                    bot_buff_index_r            <= bot_buff_index_r + 1;
                    botRAM_we                   <= FALSE;
                    botControllerState_r        <= BOT_CTLR_REG_UPDATE;
                end 
                else begin                      
                // write to ram 
                    botRAM_we                   <= TRUE;
                    botRAM_write_addr_r         <= bot_buff_ID_r[bot_buff_index_r];
                    bot_data_process_st_wr      <= bot_buff_process_st_r[bot_buff_index_r];
                    bot_data_abs_x_wr           <= bot_buff_abs_x_r[bot_buff_index_r];
                    bot_data_x_increment_wr     <= bot_buff_x_increment_r[bot_buff_index_r];
                    bot_data_y_wr               <= bot_buff_y_r[bot_buff_index_r];
                    bot_data_dir_wr             <= bot_buff_dir_r[bot_buff_index_r];
                    bot_data_seq_counter_wr     <= bot_buff_seq_counter_r[bot_buff_index_r];
                    bot_data_attack_st_wr       <= bot_buff_attack_st_r[bot_buff_index_r];
                    bot_data_walk_st_wr         <= bot_buff_walk_st_r[bot_buff_index_r];
                    bot_data_damage_wr          <= bot_buff_damage_r[bot_buff_index_r];                                           
                end                                    
            end 
            default : begin 
            /////
                botControllerState_r        <= BOT_CTLR_INIT_LOAD;                   
                botRAM_we                   <= FALSE;
                botRAM_re                   <= FALSE;
            end
        endcase 

        //////////////////////
        // MOONBOT ATTACK SEQ  
        //////////////////////
        if(attack_active_r) begin 
            
            case (bot_buff_attack_st_r[bot_buff_index_r])
                BOT_AIM  : begin 
                    color_flash_bits_r[AIM_BIT] <= ~color_flash_bits_r[AIM_BIT];
                    if(bot_buff_seq_counter_r[bot_buff_index_r] == BOT_ATTACK_SEQ_CNT) begin  
                        bot_buff_seq_counter_r[bot_buff_index_r] <= 0;
                        bot_buff_attack_st_r[bot_buff_index_r] <= BOT_FIRE;     
                    end
                    else begin 
                        bot_buff_attack_st_r[bot_buff_index_r] <= BOT_AIM; 
                        bot_buff_seq_counter_r[bot_buff_index_r] <= bot_buff_seq_counter_r[bot_buff_index_r] + 1;                        
                    end 
                end
                BOT_FIRE : begin 
                    color_flash_bits_r[AIM_BIT] <= ~color_flash_bits_r[AIM_BIT];
                    if(bot_buff_seq_counter_r[bot_buff_index_r]== BOT_ATTACK_SEQ_CNT) begin  
                        bot_buff_seq_counter_r[bot_buff_index_r] <= 0;
                        bot_buff_attack_st_r[bot_buff_index_r] <= BOT_WAIT;     
                    end
                    else begin 
                        bot_buff_attack_st_r[bot_buff_index_r] <= BOT_FIRE;                
                        bot_buff_seq_counter_r[bot_buff_index_r] <= bot_buff_seq_counter_r[bot_buff_index_r] + 1;   
                    end 
                end 
                BOT_WAIT : begin // wait interval between attacks 
                    color_flash_bits_r <= 0;
                    if(bot_buff_seq_counter_r[bot_buff_index_r] == (15)) begin  
                        bot_buff_seq_counter_r[bot_buff_index_r] <= 0;
                        bot_buff_attack_st_r[bot_buff_index_r] <= BOT_AIM;     
                    end
                    else begin
                        bot_buff_attack_st_r[bot_buff_index_r] <= BOT_WAIT;                 
                        bot_buff_seq_counter_r[bot_buff_index_r] <= bot_buff_seq_counter_r[bot_buff_index_r] + 1;   
                    end 
                end 
                default  : begin 
                    color_flash_bits_r <= 0;
                    bot_buff_attack_st_r[bot_buff_index_r] <= BOT_WAIT;
                    bot_buff_seq_counter_r[bot_buff_index_r] <= 0;
                end 
            
            endcase 
            
            attack_active_r <= FALSE;
        end    
        
        //////////////////////
        // MOONBOT WALK SEQ  
        //////////////////////   
        if(walk_active_r) begin 
            bot_buff_seq_counter_r[bot_buff_index_r] <= bot_buff_seq_counter_r[bot_buff_index_r] + 1;
            case (bot_buff_walk_st_r[bot_buff_index_r])
                WALKING_LEFT    : begin                    
                    if(bot_buff_x_increment_r[bot_buff_index_r] > 0) begin
                        bot_buff_walk_st_r[bot_buff_index_r]          <= WALKING_LEFT;
                        bot_buff_dir_r[bot_buff_index_r]          <= BOT_DIR_LEFT; 
                        bot_buff_abs_x_r[bot_buff_index_r]        <= bot_buff_abs_x_r[bot_buff_index_r] - BOT_WALK_INC;
                        bot_buff_x_increment_r[bot_buff_index_r]  <= bot_buff_x_increment_r[bot_buff_index_r] - BOT_WALK_INC;
                    end
                    else begin
                        bot_buff_dir_r[bot_buff_index_r]          <= BOT_DIR_RIGHT;  
                        bot_buff_walk_st_r[bot_buff_index_r]          <= WALKING_RIGHT;                        
                    end
                    
                end 
                WALKING_RIGHT   : begin 
                    if(bot_buff_x_increment_r[bot_buff_index_r] == 126) begin
                        bot_buff_dir_r[bot_buff_index_r]          <= BOT_DIR_LEFT; 
                        bot_buff_walk_st_r[bot_buff_index_r]          <= WALKING_LEFT;
                    end
                    else begin
                        bot_buff_walk_st_r[bot_buff_index_r]          <= WALKING_RIGHT;
                        bot_buff_dir_r[bot_buff_index_r]          <= BOT_DIR_RIGHT;     
                        bot_buff_abs_x_r[bot_buff_index_r]        <= bot_buff_abs_x_r[bot_buff_index_r] + BOT_WALK_INC;
                        bot_buff_x_increment_r[bot_buff_index_r]  <= bot_buff_x_increment_r[bot_buff_index_r] + BOT_WALK_INC;                        
                    end                
                end 
                default         : begin 
                    bot_buff_walk_st_r[bot_buff_index_r]              <= bot_buff_walk_st_r[bot_buff_index_r];
                end 
            endcase 
            walk_active_r <= FALSE;
        end 
    end 
end     

// calculate display pixels 
/*
always @ (posedge clk_i) begin  
    abs_x_r <= pix_x + abs_x0_curr_i;   
    abs_player_x_r <= player_x_i + abs_x0_curr_i;       
    if(rst_i) begin 
        for (i = 0; i < MAX_BOTS_PER_FRAME - 1; i = i + 1) begin
            bot_col_r[i]          <= 0;
            bot_row_r[i]          <= 0;    
        end     
        moonBot_active_r   <= FALSE;
    end 
    else begin 
        // EVENS - load buff registers 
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
             
        // ODDS - load buff registers 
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
*/
always @ (posedge clk_i) begin  
    abs_x_r <= pix_x + abs_x0_curr_i;   
    abs_player_x_r <= player_x_i + abs_x0_curr_i;       
    if(rst_i) begin 
        for (i = 0; i < MAX_BOTS_PER_FRAME - 1; i = i + 1) begin
            bot_col_r[i]          <= 0;
            bot_row_r[i]          <= 0;    
        end     
        moonBot_active_r   <= FALSE;
    end 
    else begin 
        // EVENS - load buff registers 
        for (i = 0; i < MAX_BOTS_PER_FRAME-1; i = i + 2) begin : EVEN_BLOCK
            if(((abs_x_r >= bot_buff_abs_x_r[i]) && (abs_x_r < (bot_buff_abs_x_r[i] + MBOT_XY))) &&
            (pix_y >= bot_buff_y_r[i]) && (pix_y < (bot_buff_y_r[i] + MBOT_XY))) begin
                bot_col_r[i]          <= abs_x_r - bot_buff_abs_x_r[i];
                bot_row_r[i]          <= pix_y - bot_buff_y_r[i];
                moonBot_active_r[i]   <= TRUE;

            end 
            else begin 
                bot_col_r[i]          <= 0;
                bot_row_r[i]          <= 0;        
                moonBot_active_r[i]   <= FALSE;

            end     
                
        end 
             
        // ODDS - load buff registers 
        for (i = 1; i < MAX_BOTS_PER_FRAME; i = i + 2) begin : ODD_BLOCK
            if(((abs_x_r >= bot_buff_abs_x_r[i]) && (abs_x_r < (bot_buff_abs_x_r[i] + MBOT_XY))) &&
            (pix_y >= bot_buff_y_r[i]) && (pix_y < (bot_buff_y_r[i] + MBOT_XY))) begin
                bot_col_r[i]          <= abs_x_r - bot_buff_abs_x_r[i];
                bot_row_r[i]          <= pix_y - bot_buff_y_r[i];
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
        inFrame_botID_e_r    <= 0;        
    end      
    else if(moonBot_active_r[2]) begin 
        bot_col_mux_e_r  <= bot_col_r[2];
        bot_row_mux_e_r  <= bot_row_r[2];  
        inFrame_botID_e_r    <= 2;        
    end  
    else if(moonBot_active_r[4]) begin 
        bot_col_mux_e_r  <= bot_col_r[4];
        bot_row_mux_e_r  <= bot_row_r[4];      
        inFrame_botID_e_r    <= 4; 
    end
    else if(moonBot_active_r[6]) begin 
        bot_col_mux_e_r  <= bot_col_r[6];
        bot_row_mux_e_r  <= bot_row_r[6];      
        inFrame_botID_e_r    <= 6;         
    end    
    else begin 
        bot_col_mux_e_r <= 0;   
        bot_row_mux_e_r <= 0;    
        inFrame_botID_e_r    <= 0; 
    end 
    
    if(moonBot_active_r[1]) begin
        bot_col_mux_o_r  <= bot_col_r[1];
        bot_row_mux_o_r  <= bot_row_r[1];     
        inFrame_botID_o_r    <= 1;
    end
    else if(moonBot_active_r[3]) begin
        bot_col_mux_o_r  <= bot_col_r[3];
        bot_row_mux_o_r  <= bot_row_r[3];     
        inFrame_botID_o_r    <= 3;
    end
    else if(moonBot_active_r[5]) begin
        bot_col_mux_o_r  <= bot_col_r[5];
        bot_row_mux_o_r  <= bot_row_r[5];     
        inFrame_botID_o_r    <= 5;
    end
    else if(moonBot_active_r[7]) begin
        bot_col_mux_o_r  <= bot_col_r[7];
        bot_row_mux_o_r  <= bot_row_r[7];     
        inFrame_botID_o_r    <= 7;
    end    
    else begin 
        bot_col_mux_o_r <= 0;
        bot_row_mux_o_r <= 0;       
        inFrame_botID_o_r    <= 0;
    end 


end 

assign bot_offset_e_w = bot_buff_process_st_r[inFrame_botID_e_r] == BOT_SEQ_DEAD ? BOT_DEAD_OFFSET : 
                       (bot_buff_process_st_r[inFrame_botID_e_r] == BOT_SEQ_WALK) && (bot_buff_seq_counter_r[inFrame_botID_e_r] < 8)    ? BOT_WALK_OFFSET_R1 : 
                       (bot_buff_process_st_r[inFrame_botID_e_r] == BOT_SEQ_WALK) && (bot_buff_seq_counter_r[inFrame_botID_e_r] < 16)   ? BOT_WALK_OFFSET_L2 :
                       (bot_buff_process_st_r[inFrame_botID_e_r] == BOT_SEQ_WALK) && (bot_buff_seq_counter_r[inFrame_botID_e_r] < 24)   ? BOT_WALK_OFFSET_R2 : BOT_WALK_OFFSET_L1;
                       
assign bot_offset_o_w = bot_buff_process_st_r[inFrame_botID_o_r] == BOT_SEQ_DEAD ? BOT_DEAD_OFFSET : 
                       (bot_buff_process_st_r[inFrame_botID_o_r] == BOT_SEQ_WALK) && (bot_buff_seq_counter_r[inFrame_botID_o_r] < 8)    ? BOT_WALK_OFFSET_R1 : 
                       (bot_buff_process_st_r[inFrame_botID_o_r] == BOT_SEQ_WALK) && (bot_buff_seq_counter_r[inFrame_botID_o_r] < 16)   ? BOT_WALK_OFFSET_L2 :
                       (bot_buff_process_st_r[inFrame_botID_o_r] == BOT_SEQ_WALK) && (bot_buff_seq_counter_r[inFrame_botID_o_r] < 24)   ? BOT_WALK_OFFSET_R2 : BOT_WALK_OFFSET_L1;


assign moonBot_addr_e_w = bot_buff_dir_r[inFrame_botID_e_r] == BOT_DIR_LEFT ? {bot_row_mux_e_r + bot_offset_e_w, bot_col_mux_e_r} : 
                                                                           {bot_row_mux_e_r + bot_offset_e_w, ~bot_col_mux_e_r};
assign moonBot_addr_o_w = bot_buff_dir_r[inFrame_botID_o_r] == BOT_DIR_LEFT ? {bot_row_mux_o_r + bot_offset_o_w, bot_col_mux_o_r} :
                                                                           {bot_row_mux_o_r + bot_offset_o_w, ~bot_col_mux_o_r};

assign moonROM_busy_o = moonROM_busy_r;
assign moonROM_addr_o = bRAM_load_addr_r[MAP_MEM_SIZE-1:0];
assign moonbotActive_o = (|(moonBot_active_r & EVEN_MASK) && (moonBot_color_e != GRN)) || (|(moonBot_active_r & ODD_MASK) && (moonBot_color_o != GRN));

// DEBUG
assign test_o = bot_buff_abs_x_r[0][7:0];//bot_arr_count_r; //{buff_bots_loaded_r[3:0], inFrame_min_index_r[3:0]};
//assign botaddr0 = bot_arr_abs_x_r[0][11:0];	
endmodule