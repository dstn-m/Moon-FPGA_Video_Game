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
    input moonROM_ready_i, bot_damaged_i, difficulty_sel_i,
    input [10:0] pix_x, pix_y, 
    input [9:0]player_x_i, player_y_i,
    input [3:0] mapROM_current_bytes_i,
    input [MG_STATEBITS-1:0] gameState_i,
    input [MAP_X_ABS_BITS-1:0]abs_x_max_curr_i, abs_x0_curr_i, 
    //output [11:0]botaddr0,
    output [7:0] test_o,
    output [10:0] bot_x_o, bot_y_o,
	output moonbotActive_o, //test_o, 
           moonROM_busy_o,
    
    output bot_fire_o, bot_dir_o,   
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
           BOT_RAM_LATCH_DATA           = 4'b0001,
           BOT_RAM_CHECK_BIT            = 4'b0010,
           BOT_RAM_SETUP_DATA           = 4'b0011,
           BOT_RAM_TOGGLE_WEN           = 4'b0100,
           BOT_RAM_SET_BIT              = 4'b0101, 
           BOT_RAM_SET_ADDR             = 4'b0110,
           BOT_RAM_BUF_CYCLE            = 4'b0111,
           BOT_RAM_LOAD_DONE            = 4'b1000,
           BOT_RAM_SET_BOSS_DATA        = 4'b1001,
           BOT_RAM_WRITE_BOSS_DATA      = 4'b1010;

           
localparam BOT_CTLR_INIT_LOAD           = 4'b0000,
           BOT_CTLR_IDLE                = 4'b0001,
           BOT_CTLR_WAIT_CYCLE          = 4'b0010,
           BOT_CTLR_SET_ADDR            = 4'b0011,
           BOT_CTLR_READ_RAM            = 4'b0100,
           BOT_CTLR_CHECK_BUFFER_BOTS   = 4'b0101,
           BOT_CTLR_CHECK_DAMAGE        = 4'b0110,
           BOT_CTLR_CHECK_PROCESS       = 4'b0111,
           BOT_CTLR_PROCESS_WALK        = 4'b1000, 
           BOT_CTLR_PROCESS_ATTACK      = 4'b1001,
           BOT_CTLR_PROCESS_DYING       = 4'b1010,
           BOT_CTLR_PROCESS_DEAD        = 4'b1011,
           BOT_CTLR_PROCESS_DONE        = 4'b1100,
           BOT_CTLR_REG_UPDATE          = 4'b1101,
           BOT_CTLR_TOGGLE_WEN          = 4'b1110;

localparam RAM_READ_EN                  = 3'b000,
           RAM_READ_RAM                 = 3'b001,
           RAM_SET_ADDR                 = 3'b010,
           RAM_READ_DONE                = 3'b011;
localparam WALKING_LEFT                 = 1'b0,
           WALKING_RIGHT                = 1'b1;
        
localparam BOT_AIM                      = 2'b00,
           BOT_FIRE                     = 2'b01,
           BOT_WAIT                     = 2'b10,
           BOT_WAIT_2                   = 2'b11;
           
localparam BOT_SEQ_WALK                 = 2'b10,
           BOT_SEQ_ATTACK               = 2'b01,
           BOT_SEQ_DEAD                 = 2'b00,
           BOT_SEQ_DYING                = 2'b11;
           
localparam BOT_DIR_LEFT                 = 1,
           BOT_DIR_RIGHT                = 0;
localparam BOT_WALK_INC                 = 1;          
           
localparam BOT_ATTACK_X_THRESH          = COL_WIDTH*4; 
localparam BOT_ATTACK_SEQ_CNT           = 8;
localparam BOT_CNTR_BITS                = 4;

localparam CRIT_HITS                    = 3; 
localparam CRIT_HITS_HARD               = 4;  
localparam AIM_BIT                      = 10,
           WAIT_BIT                     = 1;
localparam BOSS_BOT_SCALE               = 2;
localparam BOT_WALK_OFFSET_R1 = 0,
           BOT_WALK_OFFSET_R2 = 64,
           BOT_WALK_OFFSET_L1 = 128,
           BOT_WALK_OFFSET_L2 = 192,
           BOT_DEAD_OFFSET    = 256;
localparam BOT_VALID_CODE      = 8'b1010_0101;           

//////////////////////
reg [MAX_BOT_CNT_BITS-1:0]  bot_ram_count_r     = 0;                         // track the number of robots in the map   
reg [MAX_BOT_CNT_BITS-1:0]  inFrame_max_index_r = 0;                             // track bots encountered during gameplay
reg [MAX_BOT_CNT_BITS-1:0]  inFrame_index_r     = 0;
reg [MAX_BOTS_PER_FRAME-1:0]inFrame_botID_e_r, 
                            inFrame_botID_o_r,
                            inFrame_botID_r;
                            
// INITIAL RAM LOADING REGS                             
reg                         moonROM_busy_r      = TRUE;                 // set flag to true while scanning map rom for bots                                             
                            
reg                  [10:0] bRAM_y_level_r      = LEVEL0;
reg       [RAM_ST_BITS-1:0] bRAM_load_st_r      = BOT_RAM_INIT_ADDR;    // state register for loading the bot_arr
reg    [MAP_X_ABS_BITS-1:0] bRAM_load_addr_r    = 0;                    // counter for indexing through the map ROM
reg       [BOT_ST_BITS-1:0] botControllerState_r= BOT_CTLR_INIT_LOAD;   // bot controller states
//////////////////////
reg [MAP_X_ABS_BITS-1:0] abs_player_x_r;
//reg [MAP_X_ABS_BITS-1:0] abs_x_r;

wire [MAP_X_ABS_BITS-1:0] abs_x_r;
//////////////////////
// BOT RAM REGS 
reg                 [2:0] bot_ram_scan_st_r = RAM_READ_EN;
reg[MAX_BOT_CNT_BITS-1:0] bot_ram_addr_r = 0;
reg    [BOT_SEQ_BITS-1:0] bot_ram_process_st_r  [0:MAX_BOT_CNT - 1];        // bot seq status 1 = attack, 2 = walking, 0 = dead 
reg  [MAP_X_ABS_BITS-1:0] bot_ram_abs_x_r       [0:MAX_BOT_CNT - 1];        // bot absolute x coordinate 
reg                 [6:0] bot_ram_x_increment_r [0:MAX_BOT_CNT - 1];   
reg                [10:0] bot_ram_y_r           [0:MAX_BOT_CNT - 1];        // bot y coordinate
reg                       bot_ram_dir_r         [0:MAX_BOT_CNT - 1];        // bot direction 
reg     [BOT_CNTR_BITS:0] bot_ram_seq_counter_r [0:MAX_BOT_CNT - 1];        // counter for animating action sequences - attack/walking                          
reg  [ATTACK_ST_BITS-1:0] bot_ram_attack_st_r   [0:MAX_BOT_CNT - 1];        // bot attack states 
reg                       bot_ram_walk_st_r     [0:MAX_BOT_CNT - 1];        // bot walking states 
reg       [CRIT_HITS-1:0] bot_ram_damage_r      [0:MAX_BOT_CNT - 1];
reg[MAX_BOT_CNT_BITS-1:0] bot_ram_check_r       [0:MAX_BOT_CNT - 1];        // check code that bot is valid in ram 
reg[MAX_BOT_CNT-1:0]      bot_ram_boss_r;        // bot is a boss bot 
//////////////////////

//////////////////////
// BOT BUFFER REGS 
(* ram_style = "registers" *) reg[MAX_BOTS_PER_FRAME-1:0] bot_buff_valid_r = 0,
                                                          buff_bots_loaded_r = 0,
                                                          bot_buff_index_r = 0;
(* ram_style = "registers" *)reg[MAX_BOTS_PER_FRAME-1:0] bot_buff_boss_r = 0;        // bot is a boss bot                                                          
(* ram_style = "registers" *)reg  [MAX_BOT_CNT_BITS-1:0] bot_buff_ID_r             [0:MAX_BOTS_PER_FRAME - 1];
(* ram_style = "registers" *)reg                   [1:0] bot_buff_process_st_r     [0:MAX_BOTS_PER_FRAME - 1]; 
(* ram_style = "registers" *)reg    [MAP_X_ABS_BITS-1:0] bot_buff_abs_x_r          [0:MAX_BOTS_PER_FRAME - 1];        // bot absolute x coordinate 
(* ram_style = "registers" *)reg                   [6:0] bot_buff_x_increment_r    [0:MAX_BOTS_PER_FRAME - 1];   
(* ram_style = "registers" *)reg                  [10:0] bot_buff_y_r              [0:MAX_BOTS_PER_FRAME - 1];        // bot y coordinate      
(* ram_style = "registers" *)reg                         bot_buff_dir_r            [0:MAX_BOTS_PER_FRAME - 1];
(* ram_style = "registers" *)reg       [BOT_CNTR_BITS:0] bot_buff_seq_counter_r    [0:MAX_BOTS_PER_FRAME - 1];     
(* ram_style = "registers" *)reg    [ATTACK_ST_BITS-1:0] bot_buff_attack_st_r      [0:MAX_BOTS_PER_FRAME - 1];        // bot attack states 
(* ram_style = "registers" *)reg                         bot_buff_walk_st_r        [0:MAX_BOTS_PER_FRAME - 1];        // bot walking states 
(* ram_style = "registers" *)reg         [CRIT_HITS-1:0] bot_buff_damage_r         [0:MAX_BOTS_PER_FRAME - 1]; 
(* ram_style = "registers" *)reg  [MAX_BOT_CNT_BITS-1:0] bot_buff_check_r          [0:MAX_BOTS_PER_FRAME - 1];

// TEMP REGISTERS           
reg[ATTACK_ST_BITS-1:0] temp_attack_st_r;                               // bot attack states 
reg temp_walk_st_r;                                                     // bot walking states 
reg bot_fire_r;
reg walk_active_r       = FALSE, 
    attack_active_r     = FALSE;
wire boss_active_w;

// DIFFICULTY PARAMETERS 
wire [8:0] bot_attack_thresh_w;
assign bot_attack_thresh_w = (difficulty_sel_i == DIFF_EASY) ? BOT_ATTACK_X_THRESH : 
                                                               BOT_ATTACK_X_THRESH + COL_WIDTH; // BOT ATTACKS SOONER
wire [3:0] bot_fire_rate_w;
assign bot_fire_rate_w = (difficulty_sel_i == DIFF_EASY) ? 4 : 3;                               // BOT FIRE RATE INCREASED
//////////////////////
// BOT RAM DATA IN / OUT REGISTERS 
reg [MAX_BOT_CNT_BITS-1:0] botRAM_addr_r  = 0;
reg     [BOT_SEQ_BITS-1:0] bot_data_process_st_r, 
                           bot_data_process_st_wr;      
reg   [MAP_X_ABS_BITS-1:0] bot_data_abs_x_r, 
                           bot_data_abs_x_wr,
                           bot_attack_x_r = 0;       
reg                  [6:0] bot_data_x_increment_r, 
                           bot_data_x_increment_wr; 
reg                 [10:0] bot_data_y_r, 
                           bot_data_y_wr,
                           bot_attack_y_r = 0;           
reg                        bot_data_dir_r, 
                           bot_data_dir_wr;         
reg      [BOT_CNTR_BITS:0] bot_data_seq_counter_r, 
                           bot_data_seq_counter_wr; 
reg   [ATTACK_ST_BITS-1:0] bot_data_attack_st_r, 
                           bot_data_attack_st_wr;   
reg                        bot_data_walk_st_r,  
                           bot_data_walk_st_wr;     
reg        [CRIT_HITS-1:0] bot_data_damage_r, 
                           bot_data_damage_wr;  
reg [MAX_BOT_CNT_BITS-1:0] bot_data_check_r  = 0;     
reg [MAX_BOT_CNT_BITS-1:0] bot_data_check_wr = 0;
reg                        bot_data_boss_r,
                           bot_data_boss_wr;

reg [MAX_BOT_CNT-1:0] bot_damage_register; 
reg [MAX_BOT_CNT-1:0] bot_boss_check_r; 
reg bot_fire_dir_r;
reg bot_dmg_r = 0, bot_dmg_prev_r = 1;
wire bot_dmg_w;
wire boss_target_area_w;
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
          
reg bot_dying_toggle_bit = 0;           
reg [MAX_BOTS_PER_FRAME-1:0]moonBot_active_r = 0;           
wire[14:0] moonBot_addr_e_w, moonBot_addr_o_w;
wire [14:0] moonBot_addr_cmb_w;
reg [11:0]color_flash_bits_r = 0;
wire[11:0] moonBot_color_e, moonBot_color_o;
reg [11:0]color_r;

reg [3:0] mapROM_data_bit = 0;
reg [3:0] mapROM_current_bytes_r = 0;
reg [10:0] mapLevelArray [3:0];

integer i;
initial begin 
    for (i = 0; i < MAX_BOTS_PER_FRAME - 1; i = i + 1) begin
        bot_col_r[i]          <= 0;
        bot_row_r[i]          <= 0; 
        //bot_buff_y_r[i]       <= LEVEL0;
        //bot_buff_abs_x_r[i]   <= MAP_X_ABS_MAX;
    end 
    //for (i = 0; i < MAX_BOT_CNT - 1; i = i + 1) begin
        bot_damage_register  <= 0;
    //end     
    mapLevelArray[0] <= LEVEL0;
    mapLevelArray[1] <= LEVEL1;
    mapLevelArray[2] <= LEVEL2;
    mapLevelArray[3] <= LEVEL3;    
    
    //bot_data_boss_r  <= 0;
    //bot_ram_boss_r   <= 0;
end  

// PROCESS THE BOT ROM COLOR OUTPUT
always @(posedge clk_i) begin 
    //if (boss_target_area_w)
    //    color_r <= GRN;
    if(|(moonBot_active_r & EVEN_MASK) &&  moonBot_color_e != GRN) begin       
        if(bot_buff_process_st_r[inFrame_botID_e_r] == BOT_SEQ_ATTACK)           
            color_r <= moonBot_color_e + color_flash_bits_r;
        else
            color_r <= moonBot_color_e;
    end
    else if (|(moonBot_active_r & ODD_MASK) &&  moonBot_color_o != GRN) begin//moonBot_color_o != GRN) begin 
        if(bot_buff_process_st_r[inFrame_botID_o_r] == BOT_SEQ_ATTACK)           
            color_r <= moonBot_color_o + color_flash_bits_r;
        else
            color_r <= moonBot_color_o;
        //if(bot_buff_process_st_r[inFrame_botID_o_r] == BOT_SEQ_ATTACK) 
        //    color_r <= moonBot_color_o + color_flash_bits_r;
        //else
        //    color_r <= moonBot_color_o;
    end     
    else
        color_r <= GRN;       
end 

assign color_o = (boss_active_w) ? (color_r | 12'h620) : color_r;

//assign moonBot_addr_cmb_w = (|(moonBot_active_r & EVEN_MASK)) ? moonBot_addr_e_w : moonBot_addr_o_w;
///////////////////////////////////
// utilize two roms to allow overlapping bots - one rom for even indices and one for odd
moonbot_rom BOT_ROM_E (.clk_i(clk_i), .addr(moonBot_addr_e_w), .color_o(moonBot_color_e));
moonbot_rom BOT_ROM_O (.clk_i(clk_i), .addr(moonBot_addr_o_w), .color_o(moonBot_color_o));
//////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////


reg botRAM_we                   = FALSE,    // write enable 
    botRAM_we_prev              = FALSE,    // write en previous 
    botRAM_re                   = FALSE,    // read enable 
    botRAM_data_read_valid_r    = FALSE,    // read valid flag 
    botRAM_data_write_done_r    = FALSE;    // write valid flag 
    
wire botRAM_we_w = botRAM_we & ~botRAM_we_prev ? TRUE : FALSE;  // one-shot pulse - toggle high on rising edge of botRAM_we     

//////////////////////////////////////////////////////////////////////
                     
// BOT RAM WRITE 
always @ (posedge clk_i) begin
    if (rst_i) begin 
        // clear the RAM 
        for (i = 0; i < MAX_BOT_CNT - 1; i = i + 1) begin
            //botRAM_data_write_done_r              <= TRUE;
            bot_ram_process_st_r [i]  <= bot_data_process_st_wr   ;
            bot_ram_abs_x_r      [i]  <= bot_data_abs_x_wr        ;
            bot_ram_x_increment_r[i]  <= bot_data_x_increment_wr  ;
            bot_ram_y_r          [i]  <= bot_data_y_wr            ;
            bot_ram_dir_r        [i]  <= bot_data_dir_wr          ;
            bot_ram_seq_counter_r[i]  <= bot_data_seq_counter_wr  ;
            bot_ram_attack_st_r  [i]  <= bot_data_attack_st_wr    ;
            bot_ram_walk_st_r    [i]  <= bot_data_walk_st_wr      ;
            bot_ram_damage_r     [i]  <= bot_data_damage_wr       ;
            bot_ram_check_r      [i]  <= bot_data_check_wr        ;
            bot_ram_boss_r       [i]  <= bot_data_boss_wr         ;    
        end 
    end 
    else begin 
        if(botRAM_we_w) begin
            botRAM_data_write_done_r              <= TRUE;
            bot_ram_process_st_r [botRAM_addr_r]  <= bot_data_process_st_wr   ;
            bot_ram_abs_x_r      [botRAM_addr_r]  <= bot_data_abs_x_wr        ;
            bot_ram_x_increment_r[botRAM_addr_r]  <= bot_data_x_increment_wr  ;
            bot_ram_y_r          [botRAM_addr_r]  <= bot_data_y_wr            ;
            bot_ram_dir_r        [botRAM_addr_r]  <= bot_data_dir_wr          ;
            bot_ram_seq_counter_r[botRAM_addr_r]  <= bot_data_seq_counter_wr  ;
            bot_ram_attack_st_r  [botRAM_addr_r]  <= bot_data_attack_st_wr    ;
            bot_ram_walk_st_r    [botRAM_addr_r]  <= bot_data_walk_st_wr      ;
            bot_ram_damage_r     [botRAM_addr_r]  <= bot_data_damage_wr       ;
            bot_ram_check_r      [botRAM_addr_r]  <= bot_data_check_wr        ;
            bot_ram_boss_r       [botRAM_addr_r]  <= bot_data_boss_wr         ;
            
            
        end 
        else 
            botRAM_data_write_done_r                    <= FALSE;    
            
        bot_data_process_st_r                       <= bot_ram_process_st_r  [botRAM_addr_r];
        bot_data_abs_x_r                            <= bot_ram_abs_x_r       [botRAM_addr_r];
        bot_data_x_increment_r                      <= bot_ram_x_increment_r [botRAM_addr_r];
        bot_data_y_r                                <= bot_ram_y_r           [botRAM_addr_r];
        bot_data_dir_r                              <= bot_ram_dir_r         [botRAM_addr_r];
        bot_data_seq_counter_r                      <= bot_ram_seq_counter_r [botRAM_addr_r];
        bot_data_attack_st_r                        <= bot_ram_attack_st_r   [botRAM_addr_r];
        bot_data_walk_st_r                          <= bot_ram_walk_st_r     [botRAM_addr_r];
        bot_data_damage_r                           <= bot_ram_damage_r      [botRAM_addr_r];   
        bot_data_check_r                            <= bot_ram_check_r       [botRAM_addr_r];
        bot_data_boss_r                             <= bot_ram_boss_r        [botRAM_addr_r];
    end     
end 
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////// 
///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////// 
// CONTROL THE MOONBOTS  
//////////////////////////////////////////////////////////////////////
always @ (posedge clk_i) begin 
    if(rst_i) begin
            // reload bot_arr 
		bRAM_load_st_r              <= BOT_RAM_INIT_ADDR;
        bRAM_load_addr_r            <= 0;
        moonROM_busy_r              <= TRUE;     
        bot_ram_count_r             <= 0;
        bRAM_y_level_r              <= LEVEL0;
        mapROM_data_bit             <= 0;
        mapROM_current_bytes_r      <= 0;
    
    
        botRAM_re                   <= FALSE;
        botRAM_we                   <= FALSE;
        botRAM_we_prev              <= FALSE;
        botRAM_addr_r               <= 0;

        
        botControllerState_r        <= BOT_CTLR_INIT_LOAD;           
        bot_ram_scan_st_r           <= RAM_READ_EN;

        buff_bots_loaded_r          <= 0;
        bot_data_process_st_wr      <= BOT_SEQ_WALK;
        bot_data_abs_x_wr           <= 0;
        bot_data_x_increment_wr     <= MBOT_XY;             
        bot_data_y_wr               <= LEVEL3;
        bot_data_dir_wr             <= BOT_DIR_LEFT;
        bot_data_seq_counter_wr     <= 0;
        bot_data_attack_st_wr       <= BOT_AIM; 
        bot_data_walk_st_wr         <= WALKING_LEFT;
        bot_data_damage_wr          <= 0;     
        bot_data_check_wr           <= 0;
        bot_data_boss_wr            <= 0;

        
        bot_dying_toggle_bit        <= 0;
        bot_buff_valid_r            <= 0;                       // flag to indicate that the current slot of the buffer is valid         
        bot_buff_index_r            <= 0;                       // buffer index 
        attack_active_r             <= FALSE;                   // attack active flag - use to process attack states 
        walk_active_r               <= FALSE;                   // walk active flag - use to process walk states 
        bot_fire_r                  <= FALSE;
        
        bot_attack_x_r              <= 0;
        bot_attack_y_r              <= 0;
        bot_buff_boss_r             <= 0;
        bot_dmg_r                   <= 0;
        bot_dmg_prev_r              <= 1;
        //for (i = 0; i < MAX_BOT_CNT - 1; i = i + 1) begin
        bot_damage_register         <= 0;
        
        //end 
        //
        mapLevelArray[0]            <= LEVEL0;
        mapLevelArray[1]            <= LEVEL1;
        mapLevelArray[2]            <= LEVEL2;
        mapLevelArray[3]            <= LEVEL3;  

    end 
    else begin 
        // clear the ram enable bits 
        botRAM_re                   <= FALSE;
        botRAM_we                   <= FALSE;
        botRAM_we_prev              <= botRAM_we;
                
        bot_fire_r                  <= FALSE;
        
        bot_dmg_r                   <= bot_damaged_i;
        bot_dmg_prev_r              <= bot_dmg_r;
        if (bot_damaged_i) begin 
            bot_damage_register[bot_buff_ID_r[inFrame_botID_r]] <= (boss_target_area_w) ? 1'b1 : 
                                                                   (boss_active_w && ~ boss_target_area_w) ? 0 : 1'b1;
        end     
        case(botControllerState_r)        
            BOT_CTLR_INIT_LOAD       : begin 
            
                if (bRAM_load_st_r == BOT_RAM_LOAD_DONE)
                    botControllerState_r            <= BOT_CTLR_IDLE;
                else                                
                    botControllerState_r            <= BOT_CTLR_INIT_LOAD;
                ///////////////////////////////////////////////////////////////   
                // take control of the map ROM and determine the starting positions of the moon bots
                // load the 'bot RAM' with starting x,y coordinates, states, etc
                // load in a 'valid' code for each bot, otherwise was getting one random bot showing up
                // at 0,0 on the map 
                /////////////////////////////////////////////////////////////// 
                case(bRAM_load_st_r)
                    BOT_RAM_INIT_ADDR  : begin 
                        moonROM_busy_r              <= TRUE;        // flag to take control of map rom
                    
                        bRAM_load_addr_r            <= 0;
                        bot_ram_count_r             <= 0;
                        bRAM_load_st_r              <= BOT_RAM_BUF_CYCLE;
                    end 
                    ////////////////////////// 
                    BOT_RAM_LATCH_DATA : begin 
                        // wait until map module acknowledges moonROM_busy with moonROM_ready 
                        // latch the current bits from moon ROM 
                        if(moonROM_ready_i) begin
                            mapROM_current_bytes_r  <= mapROM_current_bytes_i;    
                            bRAM_load_st_r          <= BOT_RAM_CHECK_BIT;
                        end         
                        else begin          
                            bRAM_load_st_r          <= BOT_RAM_LATCH_DATA;
                        end

                    end 
                    //////////////////////////
                    BOT_RAM_CHECK_BIT : begin
                        // check if the bits from the moon ROM are 1 or 0 
                        bot_data_check_wr           <= FALSE;                 
                        bRAM_y_level_r              <= mapLevelArray[mapROM_data_bit] - BOT_Y_OFFSET;   
                            // if 1, load data into RAM 
                        if(mapROM_current_bytes_r[mapROM_data_bit]) begin 
                            bRAM_load_st_r          <= BOT_RAM_SETUP_DATA;                            
                        end             
                            // else go to next bit  
                        else begin          
                            bRAM_load_st_r          <= BOT_RAM_SET_BIT;     // bit is empty, increment to next 
                        end 
                    
                    end 
                    //////////////////////////
                    BOT_RAM_SETUP_DATA : begin
                        // set up data registers to load into RAM 
                        botRAM_addr_r               <= bot_ram_count_r;
                        bot_data_process_st_wr      <= BOT_SEQ_WALK;
                        bot_data_abs_x_wr           <= bRAM_load_addr_r << 6;
                        bot_data_x_increment_wr     <= MBOT_XY;             
                        bot_data_y_wr               <= bRAM_y_level_r;
                        bot_data_dir_wr             <= BOT_DIR_LEFT;
                        bot_data_seq_counter_wr     <= 0;
                        bot_data_attack_st_wr       <= BOT_AIM; 
                        bot_data_walk_st_wr         <= WALKING_LEFT;
                        bot_data_damage_wr          <= 0;   
                        bot_data_check_wr           <= BOT_VALID_CODE;
                        bot_data_boss_wr            <= FALSE;
                        
                        bRAM_load_st_r              <= BOT_RAM_TOGGLE_WEN;
                         
                    end
                    //////////////////////////
                    BOT_RAM_TOGGLE_WEN : begin         
                        // toggle the write enable bit 
                        bot_ram_count_r             <= bot_ram_count_r + 1; // count how many bots loaded into RAM                    
                        botRAM_we                   <= TRUE;
                        bRAM_load_st_r              <= BOT_RAM_SET_BIT;
                                
                    end
                    //////////////////////////
                    BOT_RAM_SET_BIT : begin
                        // increment to next bit from moon ROM, else increment to next ROM address 
                        if(mapROM_data_bit == 3) begin 
                            mapROM_data_bit         <= 0;
                            bRAM_load_st_r          <= BOT_RAM_SET_ADDR;
                        end             
                        else begin      
                            mapROM_data_bit         <= mapROM_data_bit + 1;
                            bRAM_load_st_r          <= BOT_RAM_CHECK_BIT;
                        end                   
                    end 
                    //////////////////////////
                    BOT_RAM_SET_ADDR   : begin 
                        // increment to next moon ROM address, unless end of ROM, then go to DONE 
                        bot_data_check_wr           <= FALSE;   // clear the valid code 
                        
                        if(bRAM_load_addr_r < MAP_MAX_ADDR) begin 
                            bRAM_load_addr_r        <= bRAM_load_addr_r + 1 ;               
                            bRAM_load_st_r          <= BOT_RAM_BUF_CYCLE;       
                        end                         
                        else begin                  
                            bRAM_load_st_r          <= (bot_ram_count_r) ? BOT_RAM_SET_BOSS_DATA : BOT_RAM_LOAD_DONE; // do not add boss if no bots loaded 
                        end        
                           
                    end        
                    //////////////////////////
                    BOT_RAM_BUF_CYCLE   : begin   
                        // buffer cycle to allow the ROM to output new data    
                        bot_data_check_wr           <= FALSE;   // clear the valid code 
                        bRAM_load_st_r              <= BOT_RAM_LATCH_DATA;                
                                
                    end         
                    //////////////////////////      
                    BOT_RAM_LOAD_DONE  : begin          
                        bRAM_load_st_r              <= BOT_RAM_LOAD_DONE; 
                        moonROM_busy_r              <= FALSE;    
                        //bot_data_boss_wr            <= 1'bz;                     
                    end   
                    //////////////////////////                    
                    BOT_RAM_SET_BOSS_DATA  : begin
                        botRAM_addr_r               <= bot_ram_count_r-1;
                        //bot_data_process_st_wr      <= BOT_SEQ_WALK;
                        //bot_data_abs_x_wr           <= bRAM_load_addr_r << 6;
                        //bot_data_x_increment_wr     <= MBOT_XY;             
                        bot_data_y_wr               <= bot_data_y_wr - MBOT_XY + 4;
                        //bot_data_dir_wr             <= BOT_DIR_LEFT;
                        //bot_data_seq_counter_wr     <= 0;
                        //bot_data_attack_st_wr       <= BOT_AIM; 
                        //bot_data_walk_st_wr         <= WALKING_LEFT;
                        //bot_data_damage_wr          <= 0;   
                        bot_data_check_wr           <= BOT_VALID_CODE;
                        bot_data_boss_wr            <= 1'b1;
                        
                        bRAM_load_st_r              <= BOT_RAM_WRITE_BOSS_DATA;                    
                    end 
                    //////////////////////////
                    BOT_RAM_WRITE_BOSS_DATA : begin 
                        botRAM_we                   <= TRUE;
                        bRAM_load_st_r              <= BOT_RAM_LOAD_DONE;
                    end 
                    //////////////////////////      
                    default: begin          
                        bRAM_load_addr_r            <= 0;
                        bRAM_load_st_r              <= BOT_RAM_INIT_ADDR;
                        moonROM_busy_r              <= FALSE;     
                        bot_data_check_wr           <= FALSE;   // clear the valid code                         
                    end             
                endcase 
                      
            end 
            /////////////////////////////////////////////////////////////// 
            BOT_CTLR_IDLE            : begin 
                //// wait for next frame
                bot_data_check_wr                   <= FALSE;   // clear the valid code 
                //if((gameState_i != MG_PLAY_LEVEL)   || 
                //   (gameState_i != MG_PLAY_LEVEL_2) ||
                //   (gameState_i != MG_PLAY_LEVEL_3)) begin  // disable bots when not actively playing level
                //    botControllerState_r            <= BOT_CTLR_IDLE;  
                //end 
                //else if(frameRefresh_i) begin
                if(frameRefresh_i && ((gameState_i == MG_PLAY_LEVEL)    ||
                                      (gameState_i == MG_PLAY_LEVEL_2)  ||
                                      (gameState_i == MG_PLAY_LEVEL_3))) begin
                
                    botControllerState_r            <= BOT_CTLR_WAIT_CYCLE; //;                   
                    buff_bots_loaded_r              <= 0;                   // clear # of bots loaded 
                    bot_buff_index_r                <= 0;                   // reset buffer index 
                    botRAM_addr_r                   <= 0;                   // start at addr 0 of RAM 
                    bot_buff_valid_r                <= 0;                   // clear the valid register each frame 
                end     
                else begin  
                    botControllerState_r            <= BOT_CTLR_IDLE;                 
                end                     
            end 
            /////////////////////////////////////////////////////////////// 
            BOT_CTLR_WAIT_CYCLE     : begin
                // buffer cycle while RAM output is updated 
                botControllerState_r                <= BOT_CTLR_READ_RAM;
            end 
            /////////////////////////////////////////////////////////////// 
            BOT_CTLR_SET_ADDR       : begin
                // 
                if((botRAM_addr_r == bot_ram_count_r) || (bot_buff_index_r == MAX_BOTS_PER_FRAME)) begin                         
                        botControllerState_r        <= BOT_CTLR_IDLE;
                end
                else begin                   
                    botRAM_addr_r                   <= botRAM_addr_r + 1;
                    botControllerState_r            <= BOT_CTLR_WAIT_CYCLE;
                end    
            end 
            /////////////////////////////////////////////////////////////// 
            BOT_CTLR_READ_RAM : begin
                if(((bot_data_abs_x_r + MBOT_XY) > abs_x0_curr_i) &&
                    (bot_data_abs_x_r <= abs_x_max_curr_i) && (bot_data_check_r == BOT_VALID_CODE)) begin
                    
                    bot_buff_ID_r[bot_buff_index_r]             <= botRAM_addr_r;     
                    bot_buff_process_st_r[bot_buff_index_r]     <= bot_data_process_st_r;  
                    bot_buff_abs_x_r[bot_buff_index_r]          <= bot_data_abs_x_r;       
                    bot_buff_x_increment_r[bot_buff_index_r]    <= bot_data_x_increment_r; 
                    bot_buff_y_r[bot_buff_index_r]              <= bot_data_y_r;           
                    bot_buff_dir_r[bot_buff_index_r]            <= bot_data_dir_r;         
                    bot_buff_seq_counter_r[bot_buff_index_r]    <= bot_data_seq_counter_r; 
                    bot_buff_attack_st_r[bot_buff_index_r]      <= bot_data_attack_st_r;   
                    bot_buff_walk_st_r[bot_buff_index_r]        <= bot_data_walk_st_r;     
                    bot_buff_damage_r[bot_buff_index_r]         <= bot_data_damage_r; 
                    bot_buff_check_r[bot_buff_index_r]          <= BOT_VALID_CODE;
                    bot_buff_boss_r[bot_buff_index_r]           <= bot_data_boss_r;   
                    bot_buff_valid_r[bot_buff_index_r]          <= TRUE; 
   
                    //if (bot_damage_register[botRAM_addr_r] && (bot_buff_damage_r[bot_buff_index_r] == 0)) begin                    
                    //    bot_buff_process_st_r[bot_buff_index_r] <= BOT_SEQ_DYING;
                    //    bot_buff_seq_counter_r[bot_buff_index_r]<= 0;
                    //    bot_buff_damage_r[bot_buff_index_r]     <= 1;
                    //end 

                    buff_bots_loaded_r                          <= bot_buff_index_r + 1;                               
                    botControllerState_r                        <= BOT_CTLR_CHECK_DAMAGE;//BOT_CTLR_CHECK_PROCESS;//BOT_CTLR_REG_UPDATE; 
                    
                    
                end 
                else begin 
                    botControllerState_r <= BOT_CTLR_SET_ADDR;               
                end 
                 
            end    
            ///////////////////////////////////////////////////////////////
            BOT_CTLR_CHECK_DAMAGE : begin 
                if (bot_buff_boss_r[bot_buff_index_r]) begin 
                    if (bot_buff_damage_r[bot_buff_index_r] == CRIT_HITS) begin
                        bot_buff_damage_r[bot_buff_index_r]         <= CRIT_HITS;
                        
                    end  
                    else if (bot_damage_register[botRAM_addr_r]) begin 
                        bot_buff_damage_r[bot_buff_index_r] <= bot_buff_damage_r[bot_buff_index_r] + 1;
                        if (bot_buff_damage_r[bot_buff_index_r] == CRIT_HITS - 1)
                            bot_buff_seq_counter_r[bot_buff_index_r]    <= 0;   // clear the seq counter before entering 'DYING' state
                    end 
                    bot_damage_register[botRAM_addr_r]  <= 0;   // clear damage register in boss slot
                    
                end 
                else if (bot_damage_register[botRAM_addr_r] && (bot_buff_damage_r[bot_buff_index_r] == 0)) begin   
                    bot_buff_process_st_r[bot_buff_index_r] <= BOT_SEQ_DYING;
                    bot_buff_seq_counter_r[bot_buff_index_r]<= 0;
                    bot_buff_damage_r[bot_buff_index_r]     <= 1;
                
                end 
                //else begin 
                //    bot_buff_process_st_r[bot_buff_index_r] <= bot_buff_process_st_r[bot_buff_index_r];
                //end
                botControllerState_r <= BOT_CTLR_CHECK_PROCESS;
                    
                    //
                    //((bot_damage_register[botRAM_addr_r] == CRIT_HITS) && (bot_buff_damage_r[bot_buff_index_r] == CRIT_HITS -1) &&
                    //     bot_buff_boss_r[bot_buff_index_r]) begin 
                    //    bot_buff_process_st_r[bot_buff_index_r] <= BOT_SEQ_DYING;
                    //    bot_buff_seq_counter_r[bot_buff_index_r]<= 0;
                    //    bot_buff_damage_r[bot_buff_index_r]     <= CRIT_HITS;                    
                    //end     
                    //if (bot_damage_register[botRAM_addr_r] && (bot_buff_damage_r[bot_buff_index_r] == 0)) begin                    
                    //    bot_buff_process_st_r[bot_buff_index_r] <= BOT_SEQ_DYING;
                    //    bot_buff_seq_counter_r[bot_buff_index_r]<= 0;
                    //    bot_buff_damage_r[bot_buff_index_r]     <= 1;
                    //end 
            
            end 
            
            /////////////////////////////////////////////////////////////// 

            BOT_CTLR_CHECK_PROCESS     : begin 
            //// check for next state of bot
                if(bot_buff_process_st_r[bot_buff_index_r] ==  BOT_SEQ_DEAD) begin
                    botControllerState_r <= BOT_CTLR_PROCESS_DEAD;             
                end   
                else if (bot_buff_process_st_r[bot_buff_index_r] == BOT_SEQ_DYING) begin   
                    botControllerState_r <= BOT_CTLR_PROCESS_DYING;
                end 
                else if (bot_buff_boss_r[bot_buff_index_r] && (bot_buff_damage_r[bot_buff_index_r] == CRIT_HITS)) begin 
                    botControllerState_r <= BOT_CTLR_PROCESS_DYING;
                end
                else if (~bot_buff_boss_r[bot_buff_index_r] && bot_buff_damage_r[bot_buff_index_r]) begin 
                    botControllerState_r <= BOT_CTLR_PROCESS_DYING;
                end     
                else if ((bot_buff_abs_x_r[bot_buff_index_r] > abs_player_x_r) && (bot_buff_abs_x_r[bot_buff_index_r] - abs_player_x_r <= bot_attack_thresh_w)) begin
                        attack_active_r                                     <= TRUE;                    // activate attack sequence
                        bot_buff_dir_r[bot_buff_index_r]                    <= BOT_DIR_LEFT;            // face the player 
                        bot_buff_process_st_r[bot_buff_index_r]             <= BOT_SEQ_ATTACK;          // attack mode
                        botControllerState_r                                <= BOT_CTLR_PROCESS_ATTACK;
                        //if(bot_buff_seq_counter_r[bot_buff_index_r] > BOT_ATTACK_SEQ_CNT && bot_buff_attack_st_r[bot_buff_index_r] != BOT_WAIT) begin        
                        //    bot_buff_seq_counter_r[bot_buff_index_r]        <= 0;                       // prev seq counter was for walking sequence
                        //    bot_buff_attack_st_r[bot_buff_index_r]          <= BOT_AIM;                 // start attack sequence with aim                            
                        //end 
                    //end                 
                end 
                // check for attack conditions 
                else if((bot_buff_abs_x_r[bot_buff_index_r] < abs_player_x_r) && (abs_player_x_r - bot_buff_abs_x_r[bot_buff_index_r] <= bot_attack_thresh_w)) begin
                        attack_active_r                                     <= TRUE;                                        // activate attack sequency 
                        bot_buff_dir_r[bot_buff_index_r]                    <= BOT_DIR_RIGHT;           // face the player 
                        bot_buff_process_st_r[bot_buff_index_r]             <= BOT_SEQ_ATTACK;          // attack mode
                        botControllerState_r                                <= BOT_CTLR_PROCESS_ATTACK;
                        //if(bot_buff_seq_counter_r[bot_buff_index_r] > BOT_ATTACK_SEQ_CNT && bot_buff_attack_st_r[bot_buff_index_r] != BOT_WAIT) begin       
                        //    bot_buff_seq_counter_r[bot_buff_index_r]        <= 0;                       // prev seq counter was for walking sequence
                        //    bot_buff_attack_st_r[bot_buff_index_r]          <= BOT_AIM;                 // start attack sequence with aim 
                        //end 
                    //end 
                end                 
                else begin 
                    attack_active_r                                         <= FALSE; 
                    botControllerState_r                                    <= BOT_CTLR_PROCESS_WALK; 
                    walk_active_r                                           <= TRUE;
                    bot_buff_attack_st_r[bot_buff_index_r]                  <= BOT_AIM;                 // start attack sequence with aim                     
                    bot_buff_process_st_r[bot_buff_index_r]                 <= BOT_SEQ_WALK;            // walk mode
                end 
                
                
            end 
            
            /////////////////////////////////////////////////////////////// 
            BOT_CTLR_PROCESS_WALK    : begin 
            //// bot is walking 
                bot_buff_process_st_r[bot_buff_index_r]         <=  BOT_SEQ_WALK;         // walk mode        
                if(walk_active_r == FALSE) begin
                    botControllerState_r                        <= BOT_CTLR_REG_UPDATE; 
                end                    
            end 
            /////////////////////////////////////////////////////////////// 
            BOT_CTLR_PROCESS_ATTACK  : begin 
            //// bot is attacking                 
                bot_buff_process_st_r[bot_buff_index_r]         <=  BOT_SEQ_ATTACK;         // attack mode                
                if(attack_active_r == FALSE) begin
                    botControllerState_r                        <= BOT_CTLR_REG_UPDATE; 
                end                
            end 
            /////////////////////////////////////////////////////////////// 
            BOT_CTLR_PROCESS_DYING   : begin
                bot_dying_toggle_bit                            <= (bot_buff_seq_counter_r[bot_buff_index_r][2:0] & 3'b111) ? ~bot_dying_toggle_bit : bot_dying_toggle_bit;
                if(&bot_buff_seq_counter_r[bot_buff_index_r]) begin
                    bot_buff_seq_counter_r[bot_buff_index_r]    <= 0;
                    bot_buff_process_st_r[bot_buff_index_r]     <=  BOT_SEQ_DEAD;
                end 
                else begin
                    bot_buff_seq_counter_r[bot_buff_index_r]    <= bot_buff_seq_counter_r[bot_buff_index_r] + 1;
                    bot_buff_process_st_r[bot_buff_index_r]     <= (bot_dying_toggle_bit) ? BOT_SEQ_DYING : BOT_SEQ_WALK;
                end 
                                                 
                botControllerState_r <= BOT_CTLR_REG_UPDATE;  
            end 
            /////////////////////////////////////////////////////////////// 
            BOT_CTLR_PROCESS_DEAD    : begin 
            //// bot is dead 
                bot_buff_process_st_r[bot_buff_index_r]         <= BOT_SEQ_DEAD;
                botControllerState_r                            <= BOT_CTLR_REG_UPDATE;            
            
            end 
            /////////////////////////////////////////////////////////////// 
            BOT_CTLR_REG_UPDATE      : begin 
                // update RAM registers 

                bot_data_process_st_wr      <= bot_buff_process_st_r[bot_buff_index_r];
                bot_data_abs_x_wr           <= bot_buff_abs_x_r[bot_buff_index_r];
                bot_data_x_increment_wr     <= bot_buff_x_increment_r[bot_buff_index_r];
                bot_data_y_wr               <= bot_buff_y_r[bot_buff_index_r];
                bot_data_dir_wr             <= bot_buff_dir_r[bot_buff_index_r];
                bot_data_seq_counter_wr     <= bot_buff_seq_counter_r[bot_buff_index_r];
                bot_data_attack_st_wr       <= bot_buff_attack_st_r[bot_buff_index_r];
                bot_data_walk_st_wr         <= bot_buff_walk_st_r[bot_buff_index_r];
                bot_data_damage_wr          <= bot_buff_damage_r[bot_buff_index_r];                     
                bot_data_check_wr           <= BOT_VALID_CODE;
                bot_data_boss_wr            <= bot_buff_boss_r[bot_buff_index_r]; 
                botControllerState_r        <= BOT_CTLR_TOGGLE_WEN;            
            
            end 
            /////////////////////////////////////////////////////////////// 
            BOT_CTLR_TOGGLE_WEN : begin 
                // toggle write enable bit 
                botRAM_we                   <= TRUE;
                botControllerState_r        <= BOT_CTLR_SET_ADDR;
                bot_buff_index_r            <= bot_buff_index_r + 1;
            end 
            /////////////////////////////////////////////////////////////// 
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
                    // color flash bit used to alter color of bots when in attack mode 
                    color_flash_bits_r[AIM_BIT+1] <= (bot_buff_seq_counter_r[bot_buff_index_r]<4) ? ~color_flash_bits_r[AIM_BIT+1] : color_flash_bits_r[AIM_BIT+1];
                    if(bot_buff_seq_counter_r[bot_buff_index_r] == BOT_ATTACK_SEQ_CNT) begin  
                        color_flash_bits_r[AIM_BIT+1]               <= 0;           // clear flash bit 
                        bot_buff_seq_counter_r[bot_buff_index_r]    <= 0;           // 
                        bot_buff_attack_st_r[bot_buff_index_r]      <= BOT_FIRE;     
                    end
                    else begin 
                        bot_buff_attack_st_r[bot_buff_index_r]      <= BOT_AIM; 
                        bot_buff_seq_counter_r[bot_buff_index_r]    <= bot_buff_seq_counter_r[bot_buff_index_r] + 1;                        
                    end 
                end
                BOT_FIRE : begin 
                    color_flash_bits_r[AIM_BIT] <= (bot_buff_seq_counter_r[bot_buff_index_r]< 4) ? ~color_flash_bits_r[AIM_BIT] : color_flash_bits_r[AIM_BIT];
                    if(bot_buff_seq_counter_r[bot_buff_index_r]== BOT_ATTACK_SEQ_CNT) begin  
                        bot_buff_seq_counter_r[bot_buff_index_r]    <= 0;
                        bot_buff_attack_st_r[bot_buff_index_r]      <= BOT_WAIT;    
                        bot_fire_r                                  <= TRUE;                        
                    end
                    else begin 
                        bot_buff_attack_st_r[bot_buff_index_r] <= BOT_FIRE;                
                        bot_buff_seq_counter_r[bot_buff_index_r]    <= bot_buff_seq_counter_r[bot_buff_index_r] + 1;   
                        bot_fire_r                                  <= FALSE;   // export trigger signal for lasers
                    end 
                    // export bot coordinates, direction 
                    bot_attack_x_r                                  <= (bot_buff_dir_r[bot_buff_index_r] == BOT_DIR_RIGHT) ? bot_buff_abs_x_r[bot_buff_index_r] - abs_x0_curr_i + 62 : 
                                                                                                                             bot_buff_abs_x_r[bot_buff_index_r] - abs_x0_curr_i + 2;
                    bot_attack_y_r                                  <= bot_buff_y_r[bot_buff_index_r] + 24; 
                    bot_fire_dir_r                                  <= bot_buff_dir_r[bot_buff_index_r];
                end 
                BOT_WAIT : begin // wait interval between attacks 
                    color_flash_bits_r[WAIT_BIT] <= (bot_buff_seq_counter_r[bot_buff_index_r]< 15) ? ~color_flash_bits_r[WAIT_BIT] : color_flash_bits_r[WAIT_BIT];
                    color_flash_bits_r[AIM_BIT]  <= (bot_buff_seq_counter_r[bot_buff_index_r]< 15) ? ~color_flash_bits_r[AIM_BIT] : color_flash_bits_r[AIM_BIT];
                    if((difficulty_sel_i == DIFF_EASY) && (&bot_buff_seq_counter_r[bot_buff_index_r])) begin  
                        bot_buff_seq_counter_r[bot_buff_index_r]    <= 0;
                        bot_buff_attack_st_r[bot_buff_index_r]      <= bot_buff_boss_r[bot_buff_index_r] ? BOT_AIM : BOT_WAIT_2;    // boss bot shoots more rapidly 
                    end
                    else if((difficulty_sel_i == DIFF_HARD) && (&bot_buff_seq_counter_r[bot_buff_index_r][BOT_CNTR_BITS-1:0])) begin  
                        bot_buff_seq_counter_r[bot_buff_index_r]    <= 0;
                        bot_buff_attack_st_r[bot_buff_index_r]      <= bot_buff_boss_r[bot_buff_index_r] ? BOT_AIM : BOT_WAIT_2;    // boss bot shoots more rapidly 
                    end                    
                    else begin
                        bot_buff_attack_st_r[bot_buff_index_r]      <= BOT_WAIT;                 
                        bot_buff_seq_counter_r[bot_buff_index_r]    <= bot_buff_seq_counter_r[bot_buff_index_r] + 1;   
                        
                    end 
                end 
                BOT_WAIT_2 : begin 
                    color_flash_bits_r[WAIT_BIT] <= (bot_buff_seq_counter_r[bot_buff_index_r]< 15) ? ~color_flash_bits_r[WAIT_BIT] : color_flash_bits_r[WAIT_BIT];
                    color_flash_bits_r[AIM_BIT]  <= (bot_buff_seq_counter_r[bot_buff_index_r]< 15) ? ~color_flash_bits_r[AIM_BIT] : color_flash_bits_r[AIM_BIT];
                    if((difficulty_sel_i == DIFF_EASY) && (&bot_buff_seq_counter_r[bot_buff_index_r])) begin  
                        bot_buff_seq_counter_r[bot_buff_index_r]    <= 0;
                        bot_buff_attack_st_r[bot_buff_index_r]      <= BOT_AIM;     
                    end    
                    else if((difficulty_sel_i == DIFF_HARD) && (&bot_buff_seq_counter_r[bot_buff_index_r][BOT_CNTR_BITS-1:0])) begin  
                        bot_buff_seq_counter_r[bot_buff_index_r]    <= 0;
                        bot_buff_attack_st_r[bot_buff_index_r]      <= BOT_AIM;
                    end                     
                    else begin
                        bot_buff_attack_st_r[bot_buff_index_r]      <= BOT_WAIT_2;                 
                        bot_buff_seq_counter_r[bot_buff_index_r]    <= bot_buff_seq_counter_r[bot_buff_index_r] + 1;   
                    end                 
                end 
                default  : begin 
                    color_flash_bits_r                              <= 0;
                    bot_buff_attack_st_r[bot_buff_index_r]          <= BOT_WAIT;
                    bot_buff_seq_counter_r[bot_buff_index_r]        <= 0;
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
                        bot_buff_walk_st_r[bot_buff_index_r]        <= WALKING_LEFT;
                        bot_buff_dir_r[bot_buff_index_r]            <= BOT_DIR_LEFT; 
                        bot_buff_abs_x_r[bot_buff_index_r]          <= bot_buff_abs_x_r[bot_buff_index_r] - BOT_WALK_INC;
                        bot_buff_x_increment_r[bot_buff_index_r]    <= bot_buff_x_increment_r[bot_buff_index_r] - BOT_WALK_INC;
                    end
                    else begin
                        bot_buff_dir_r[bot_buff_index_r]            <= BOT_DIR_RIGHT;  
                        bot_buff_walk_st_r[bot_buff_index_r]        <= WALKING_RIGHT;                        
                    end
                    
                end 
                WALKING_RIGHT   : begin 
                    if(bot_buff_x_increment_r[bot_buff_index_r] == 126) begin
                        bot_buff_dir_r[bot_buff_index_r]            <= BOT_DIR_LEFT; 
                        bot_buff_walk_st_r[bot_buff_index_r]        <= WALKING_LEFT;
                    end
                    else begin
                        bot_buff_walk_st_r[bot_buff_index_r]        <= WALKING_RIGHT;
                        bot_buff_dir_r[bot_buff_index_r]            <= BOT_DIR_RIGHT;     
                        bot_buff_abs_x_r[bot_buff_index_r]          <= bot_buff_abs_x_r[bot_buff_index_r] + BOT_WALK_INC;
                        bot_buff_x_increment_r[bot_buff_index_r]    <= bot_buff_x_increment_r[bot_buff_index_r] + BOT_WALK_INC;                        
                    end                
                end 
                default         : begin 
                    bot_buff_walk_st_r[bot_buff_index_r]            <= bot_buff_walk_st_r[bot_buff_index_r];
                end 
            endcase 
            walk_active_r                                           <= FALSE;
        end 
    end 
end     
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////  
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////// 
assign abs_x_r = pix_x + abs_x0_curr_i;

always @ (posedge clk_i) begin  
    //abs_x_r <= pix_x + abs_x0_curr_i;   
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
        for (i = 0; i < MAX_BOTS_PER_FRAME - 1; i = i + 2) begin : EVEN_BLOCK
            if(((abs_x_r >= bot_buff_abs_x_r[i]) && (abs_x_r < (bot_buff_abs_x_r[i] + (MBOT_XY << bot_buff_boss_r[i])))) &&
                (pix_y   >= bot_buff_y_r[i])     && (pix_y   < (bot_buff_y_r[i]     + (MBOT_XY << bot_buff_boss_r[i])))) begin
                bot_col_r[i]          <= (abs_x_r   - bot_buff_abs_x_r[i])  >> bot_buff_boss_r[i];
                bot_row_r[i]          <= (pix_y     - bot_buff_y_r[i])      >> bot_buff_boss_r[i];
                
                moonBot_active_r[i]   <= bot_buff_valid_r[i] ? TRUE : FALSE;
                bot_boss_check_r[i]   <= bot_buff_boss_r[i]  ? TRUE: FALSE;
            end 
            else begin 
                bot_col_r[i]          <= 0;
                bot_row_r[i]          <= 0;        
                moonBot_active_r[i]   <= FALSE;
                bot_boss_check_r[i]   <= FALSE;

            end     
               
        end 
             
        // ODDS - load buff registers 
        for (i = 1; i < MAX_BOTS_PER_FRAME; i = i + 2) begin : ODD_BLOCK
            if(((abs_x_r >= bot_buff_abs_x_r[i]) && (abs_x_r < (bot_buff_abs_x_r[i] + (MBOT_XY << bot_buff_boss_r[i])))) &&
                (pix_y   >= bot_buff_y_r[i])     && (pix_y   < (bot_buff_y_r[i]     + (MBOT_XY << bot_buff_boss_r[i])))) begin
                bot_col_r[i]          <= (abs_x_r   - bot_buff_abs_x_r[i])  >> bot_buff_boss_r[i];
                bot_row_r[i]          <= (pix_y     - bot_buff_y_r[i])      >> bot_buff_boss_r[i];
                
                moonBot_active_r[i]   <= bot_buff_valid_r[i] ? TRUE : FALSE;
                bot_boss_check_r[i]   <= bot_buff_boss_r[i]  ? TRUE: FALSE;

            end    
            else begin 
                bot_col_r[i]          <= 0;
                bot_row_r[i]          <= 0;               
                moonBot_active_r[i]   <= FALSE;
                bot_boss_check_r[i]   <= FALSE;
            end    
        end    
    end
end  



// SELECT ACTIVE BOTS TO DISPLAY - START WITH LOWEST INDEX FIRST 
always @(*) begin
    // EVEN MUX 
    if(moonBot_active_r[0]) begin//&& bot_buff_valid_r[0]) begin 
        bot_col_mux_e_r         <= bot_col_r[0];
        bot_row_mux_e_r         <= bot_row_r[0];   
        inFrame_botID_e_r       <= 0;        
    end      
    else if(moonBot_active_r[2]) begin// && bot_buff_valid_r[2]) begin 
        bot_col_mux_e_r         <= bot_col_r[2];
        bot_row_mux_e_r         <= bot_row_r[2];  
        inFrame_botID_e_r       <= 2;        
    end  
    else if(moonBot_active_r[4]) begin// && bot_buff_valid_r[4]) begin 
        bot_col_mux_e_r         <= bot_col_r[4];
        bot_row_mux_e_r         <= bot_row_r[4];      
        inFrame_botID_e_r       <= 4; 
    end
    else if(moonBot_active_r[6]) begin// && bot_buff_valid_r[6]) begin 
        bot_col_mux_e_r         <= bot_col_r[6];
        bot_row_mux_e_r         <= bot_row_r[6];      
        inFrame_botID_e_r       <= 6;         
    end    
    else begin 
        bot_col_mux_e_r         <= 0;   
        bot_row_mux_e_r         <= 0;    
        inFrame_botID_e_r       <= 8;//8'bzzzzzzzz; 
    end 
    // ODD MUX 
    if(moonBot_active_r[1]) begin// && bot_buff_valid_r[1]) begin
        bot_col_mux_o_r         <= bot_col_r[1];
        bot_row_mux_o_r         <= bot_row_r[1];     
        inFrame_botID_o_r       <= 1;
    end
    else if(moonBot_active_r[3]) begin// && bot_buff_valid_r[3]) begin
        bot_col_mux_o_r         <= bot_col_r[3];
        bot_row_mux_o_r         <= bot_row_r[3];     
        inFrame_botID_o_r       <= 3;
    end
    else if(moonBot_active_r[5]) begin// && bot_buff_valid_r[5]) begin
        bot_col_mux_o_r         <= bot_col_r[5];
        bot_row_mux_o_r         <= bot_row_r[5];     
        inFrame_botID_o_r       <= 5;
    end
    else if(moonBot_active_r[7]) begin// && bot_buff_valid_r[7]) begin
        bot_col_mux_o_r         <= bot_col_r[7];
        bot_row_mux_o_r         <= bot_row_r[7];     
        inFrame_botID_o_r       <= 7;
    end    
    else begin 
        bot_col_mux_o_r         <= 0;
        bot_row_mux_o_r         <= 0;       
        inFrame_botID_o_r       <= 9;//8'bzzzzzzzz;
    end 

    if(inFrame_botID_o_r < 9)//!= 8'bzzzzzzzz)
        inFrame_botID_r         <= inFrame_botID_o_r;
    else 
        inFrame_botID_r         <= inFrame_botID_e_r;
end 

assign bot_offset_e_w   = bot_buff_process_st_r[inFrame_botID_e_r] == BOT_SEQ_DEAD  ? BOT_DEAD_OFFSET : 
                          bot_buff_process_st_r[inFrame_botID_e_r] == BOT_SEQ_DYING ? BOT_DEAD_OFFSET : 
                         (bot_buff_process_st_r[inFrame_botID_e_r] == BOT_SEQ_WALK) && (bot_buff_seq_counter_r[inFrame_botID_e_r] < 8)    ? BOT_WALK_OFFSET_R1 : 
                         (bot_buff_process_st_r[inFrame_botID_e_r] == BOT_SEQ_WALK) && (bot_buff_seq_counter_r[inFrame_botID_e_r] < 16)   ? BOT_WALK_OFFSET_L2 :
                         (bot_buff_process_st_r[inFrame_botID_e_r] == BOT_SEQ_WALK) && (bot_buff_seq_counter_r[inFrame_botID_e_r] < 24)   ? BOT_WALK_OFFSET_R2 : BOT_WALK_OFFSET_L1;
                       
assign bot_offset_o_w   = bot_buff_process_st_r[inFrame_botID_o_r] == BOT_SEQ_DEAD  ? BOT_DEAD_OFFSET : 
                          bot_buff_process_st_r[inFrame_botID_o_r] == BOT_SEQ_DYING ? BOT_DEAD_OFFSET :
                         (bot_buff_process_st_r[inFrame_botID_o_r] == BOT_SEQ_WALK) && (bot_buff_seq_counter_r[inFrame_botID_o_r] < 8)    ? BOT_WALK_OFFSET_R1 : 
                         (bot_buff_process_st_r[inFrame_botID_o_r] == BOT_SEQ_WALK) && (bot_buff_seq_counter_r[inFrame_botID_o_r] < 16)   ? BOT_WALK_OFFSET_L2 :
                         (bot_buff_process_st_r[inFrame_botID_o_r] == BOT_SEQ_WALK) && (bot_buff_seq_counter_r[inFrame_botID_o_r] < 24)   ? BOT_WALK_OFFSET_R2 : BOT_WALK_OFFSET_L1;


assign moonBot_addr_e_w = bot_buff_dir_r[inFrame_botID_e_r] == BOT_DIR_LEFT ?   {bot_row_mux_e_r + bot_offset_e_w, bot_col_mux_e_r} : 
                                                                                {bot_row_mux_e_r + bot_offset_e_w, ~bot_col_mux_e_r};
assign moonBot_addr_o_w = bot_buff_dir_r[inFrame_botID_o_r] == BOT_DIR_LEFT ?   {bot_row_mux_o_r + bot_offset_o_w, bot_col_mux_o_r} :
                                                                                {bot_row_mux_o_r + bot_offset_o_w, ~bot_col_mux_o_r};

assign moonROM_busy_o   = moonROM_busy_r;
assign moonROM_addr_o   = bRAM_load_addr_r[MAP_MEM_SIZE-1:0];
assign moonbotActive_o  = (|(moonBot_active_r & EVEN_MASK) && (moonBot_color_e != GRN)) || (|(moonBot_active_r & ODD_MASK) && (moonBot_color_o != GRN));
//(moonBot_color_o != GRN));
assign boss_target_area_w = (boss_active_w && (abs_x_r >= (bot_buff_abs_x_r[inFrame_botID_r] + 38)) && (abs_x_r < (bot_buff_abs_x_r[inFrame_botID_r] + 90)) &&
                                              (pix_y   >= (bot_buff_y_r[inFrame_botID_r] + 12))      && (pix_y   < (bot_buff_y_r[inFrame_botID_r] + 44)));
assign bot_dmg_w        = bot_dmg_r & ~bot_dmg_prev_r;                            
assign bot_x_o          = bot_attack_x_r;
assign bot_y_o          = bot_attack_y_r;
assign bot_fire_o       = bot_fire_r;
assign bot_dir_o        = bot_fire_dir_r;

assign boss_active_w    = |bot_boss_check_r;
// DEBUG
assign test_o[0]           = boss_active_w;//test_o[0] = botControllerState_r == BOT_CTLR_IDLE? 1:0;//bot_buff_abs_x_r[0][7:0];//bot_ram_count_r; //{buff_bots_loaded_r[3:0], inFrame_min_index_r[3:0]};
//assign botaddr0 = bot_ram_abs_x_r[0][11:0];	
endmodule