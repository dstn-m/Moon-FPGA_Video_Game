`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 05/05/2024
// Design Name: 
// Module Name: Graphics Controller
// Project Name: Moon Game  
// Target Devices: Basys3
// Tool Versions: 
// Description: 
// 
//////////////////////////////////////////////////////////////////////////////////



module GraphicsController #( 
                            `include "MoonGameMapParams.v"
                            ,
                            `include "MoonGameParams.v"
                            )
(
    input clk_i, clk100MHz_i, rst_i,
    input [10:0] px_i, py_i, 
    input fwd_i, rvs_i, jump_i, mid_i,
    input disp_active_i, screenRefresh_i,
    input [MG_STATEBITS-1:0] gameState_i,
    input [2:0] map_select_i,
    input difficulty_sel_i,
    output [PLAYER_MAX_DAMAGE-1:0]damage_o,
    output endOfMap_o,
    output ready_next_o,
    output moonROM_busy_o,
    output [11:0] color_o
    );
 
 //`include "MoonGameMapParams.v"
 
 // REGISTERS
//----------
reg [11:0] color_r;
reg [10:0] animate_transition_counter_r = 0; 
// WIRES
wire moonROM_busy_w, moonbotActive_w, moonROM_ready_w;
wire [MAP_MEM_SIZE-1:0] moonROM_addr_w;
wire [3:0] mapROM_current_bytes_w;
wire [MAP_X_ABS_BITS-1:0]abs_x_max_curr_w, abs_x0_curr_w;

wire player_fire_w, 
     playerLaser_active_w, 
     player_dir_w;
wire[9:0] player_x_w, 
          player_y_w;
wire [3:0]surfaceActive_w, 
          currColDisplay_w;
          
wire char_body_w, 
     char_active_w, 
     map_active_w, 
     bg_active_w,
     text_active_w, 
     logo_active_w,
     moon_border_w;
wire collision_left_w, 
     collision_right_w, 
     grounded_w;
     
wire frameLoaded_w;


wire [11:0] char_color_w, 
            text_color_w, 
            game_map_color_w, 
            logo_color_w, 
            laser_color_w,
            moonbot_color_w;

wire[10:0] bot_x_w, bot_y_w;
wire botLaser_active_w, bot_dir_w;
//////////////////////////////////////////////////////////////////////////////////    
wire bot_damaged_w = moonbotActive_w && playerLaser_active_w;
wire bot_fire_w;
//////////////////////////////////////////////////////////////////////////////////                        
// DRAW LOGO DURING SPLASH SCREEN
//////////////////////////////////////////////////////////////////////////////////
localparam LOGO_W            = 64;
localparam LOGO_H            = 48;
localparam LOGO_X            = 180;
localparam LOGO_Y            = 64;
localparam LOGOSCALE         = 4;
///////////////////////////////////
wire [5:0] logoCol_w; 
wire [6:0] logoRow_w;
wire [10:0]logoX_w, logoY_w;
wire [2:0] logo_scale_w;
wire [11:0]logoAddr_w;
reg  [6:0] logoShift_r = 0;  
reg  [7:0] logoShift_LUT [7:0];
///////////////////////////////////
initial begin
    // second nibble of LUT is x inc
    // first nibble of LUT is y inc
    logoShift_LUT[0] = 8'h4_4;
    logoShift_LUT[1] = 8'h8_0;
    logoShift_LUT[2] = 8'hC_4;
    logoShift_LUT[3] = 8'hF_8;
    logoShift_LUT[4] = 8'hC_C;
    logoShift_LUT[5] = 8'h8_F;
    logoShift_LUT[6] = 8'h4_C;
    logoShift_LUT[7] = 8'h0_8;
end
///////////////////////////////////
// basic roll-over counter to increment start position of MOON logo for basic animation during splash screen
always @(posedge clk100MHz_i) begin
    if (rst_i) begin
        logoShift_r <= 0;
    end
    else begin
        if(frameLoaded_w) begin
            logoShift_r <= logoShift_r + 1;
        end     
    end 
end    
///////////////////////////////////
// use upper bits of logoShift_r as a 'slow clock' to incrememnt LUT
// select x / y nibbles for x / y addresses
assign logoX_w          = LOGO_X + logoShift_LUT[logoShift_r[6:4]][7:4];
assign logoY_w          = LOGO_Y + logoShift_LUT[logoShift_r[6:4]][3:0];

assign logo_active_w    = //(gameState_i == MG_SPLASH_SCRN) && 
                          (px_i > logoX_w) && (px_i < logoX_w + LOGO_W*LOGOSCALE + 1) && 
                          (py_i > logoY_w) && (py_i < logoY_w + LOGO_H*LOGOSCALE + 1) ? 1 : 0;

assign logoCol_w        = (px_i - logoX_w) >> (LOGOSCALE>>1);
assign logoRow_w        = (py_i - logoY_w) >> (LOGOSCALE>>1);

assign logoAddr_w       = {logoRow_w, logoCol_w};
//////////////////////////////////////////////////////////////////////////////////
// PLAYER LIFE INDICATORS 
// Player has 5 lives per game. Display one orb per life
//////////////////////////////////////////////////////////////////////////////////
localparam LIFE_ORB_W            = 16;
localparam LIFE_ORB_H            = 16;
localparam LIFE_ORB_Y            = 8;
localparam ORB_X_SEPARATION      = 24;
localparam LIFE_ORB_1_X          = 500;
localparam LIFE_ORB_2_X          = LIFE_ORB_1_X + ORB_X_SEPARATION;
localparam LIFE_ORB_3_X          = LIFE_ORB_2_X + ORB_X_SEPARATION;
localparam LIFE_ORB_4_X          = LIFE_ORB_3_X + ORB_X_SEPARATION;
localparam LIFE_ORB_5_X          = LIFE_ORB_4_X + ORB_X_SEPARATION;

reg color_toggle;
wire [PLAYER_MAX_DAMAGE-1:0] damage_display_w;

wire [3:0] orb_col_w, orb_row_w;
wire[8:0] orb_addr_w;
wire [PLAYER_MAX_DAMAGE-1:0] orb_active_w;
wire[11:0] orb_color_w;

assign orb_col_w        = (px_i < LIFE_ORB_2_X) ? (px_i - LIFE_ORB_1_X):
                          (px_i < LIFE_ORB_3_X) ? (px_i - LIFE_ORB_2_X):
                          (px_i < LIFE_ORB_4_X) ? (px_i - LIFE_ORB_3_X):
                          (px_i < LIFE_ORB_5_X) ? (px_i - LIFE_ORB_4_X):
                                                  (px_i - LIFE_ORB_5_X);
assign orb_row_w        = (py_i - LIFE_ORB_Y);

assign orb_active_w[PLAYER_MAX_DAMAGE-1]     = (orb_color_w != GRN) && 
                                               (px_i > LIFE_ORB_1_X) && (px_i < LIFE_ORB_1_X + LIFE_ORB_W) && 
                                               (py_i > LIFE_ORB_Y) &&   (py_i < LIFE_ORB_Y + LIFE_ORB_H) &&
                                               damage_display_w[PLAYER_MAX_DAMAGE-1] ? 1 : 0;
assign orb_active_w[PLAYER_MAX_DAMAGE-2]     = (orb_color_w != GRN) && 
                                               (px_i > LIFE_ORB_2_X) && (px_i < LIFE_ORB_2_X + LIFE_ORB_W) && 
                                               (py_i > LIFE_ORB_Y) &&   (py_i < LIFE_ORB_Y + LIFE_ORB_H) &&
                                               damage_display_w[PLAYER_MAX_DAMAGE-2] ? 1 : 0;
assign orb_active_w[PLAYER_MAX_DAMAGE-3]     = (orb_color_w != GRN) && 
                                               (px_i > LIFE_ORB_3_X) && (px_i < LIFE_ORB_3_X + LIFE_ORB_W) && 
                                               (py_i > LIFE_ORB_Y) &&   (py_i < LIFE_ORB_Y + LIFE_ORB_H) &&
                                               damage_display_w[PLAYER_MAX_DAMAGE-3] ? 1 : 0;  
assign orb_active_w[PLAYER_MAX_DAMAGE-4]     = (orb_color_w != GRN) && 
                                               (px_i > LIFE_ORB_4_X) && (px_i < LIFE_ORB_4_X + LIFE_ORB_W) && 
                                               (py_i > LIFE_ORB_Y) &&   (py_i < LIFE_ORB_Y + LIFE_ORB_H) &&
                                               damage_display_w[PLAYER_MAX_DAMAGE-4] ? 1 : 0;    
assign orb_active_w[PLAYER_MAX_DAMAGE-5]     = (orb_color_w != GRN) && 
                                               (px_i > LIFE_ORB_5_X) && (px_i < LIFE_ORB_5_X + LIFE_ORB_W) && 
                                               (py_i > LIFE_ORB_Y) &&   (py_i < LIFE_ORB_Y + LIFE_ORB_H) &&
                                               damage_display_w[PLAYER_MAX_DAMAGE-5] ? 1 : 0;                                               
                          
assign orb_addr_w = {orb_row_w, orb_col_w}; 
//////////////////////////////////////////////////////////////////////////////////
// DRAW MOON DURING LEVEL PLAY
//////////////////////////////////////////////////////////////////////////////////
localparam MOON_W            = 64;
localparam MOON_H            = 64;
localparam MOON_X            = 350;
localparam MOON_Y            = 64;
localparam MOONSCALE         = 2;

wire [5:0] moon_col_w, moon_row_w;
wire[11:0] moon_addr_w;
wire moon_active_w;
wire[11:0] moon_color_w;

reg [3:0] moon_adj_r = 0;
reg [10:0] moon_x_r = MOON_X;
reg [9:0] moon_y_r = MOON_Y;

always @(posedge clk100MHz_i) begin
    if (rst_i) begin
        moon_x_r <= MOON_X;
        moon_y_r <= MOON_Y;
    end
    else begin
        // animate falling moon when game over 
        if (damage_display_w == 0) begin 
            if(frameLoaded_w) begin
                    if (moon_y_r >=  MAX_Y_CNT)
                        moon_y_r <= MAX_Y_CNT;
                    else 
                        moon_y_r <= moon_y_r + 4;

                moon_x_r  <= MOON_X + logoShift_LUT[logoShift_r[6:4]][7:4];
                 
            end   
        end 
        else begin 
            moon_x_r <= MOON_X;
            moon_y_r <= MOON_Y;        
        end 
    end 
end


assign moon_col_w        = (px_i - moon_x_r) >> (MOONSCALE>>1);
assign moon_row_w        = (py_i - moon_y_r) >> (MOONSCALE>>1);

assign moon_active_w    = (moon_color_w != GRN) && 
                          (px_i > moon_x_r) && (px_i < moon_x_r + MOON_W*MOONSCALE) && 
                          (py_i > moon_y_r) && (py_i < moon_y_r + MOON_H*MOONSCALE) ? 1 : 0;
                          
assign moon_addr_w = {moon_row_w, moon_col_w}; 


//////////////////////////////////////////////////////////////////////////////////   
//////////////////////////////////////////////////////////////////////////////////
// DRAW ESCAPE POD WHEN PLAYER IS VICTORIOUS
//////////////////////////////////////////////////////////////////////////////////
localparam POD_W            = 16;
localparam POD_H            = 64 + 16;
localparam POD_X            = 512;
localparam POD_Y            = MAX_Y_CNT + 1;// + 160;
localparam PODSCALE         = 2;
localparam POD_SHIFT        = 2;

wire [3:0] pod_col_w; 
wire [6:0] pod_row_w;
wire[10:0] pod_addr_w;
wire pod_active_w;
wire[11:0] pod_color_w;

wire[8:0] pod_height_w;
reg[8:0] pod_visible_w = POD_H * PODSCALE ;

//reg signed [12:0]  pod_bot_y_r  = POD_Y;
reg [11:0]  pod_bot_y_r  = POD_Y + POD_H* PODSCALE ,
            pod_top_y_r  = MAX_Y_CNT;

always @(posedge clk100MHz_i) begin
    if (rst_i) begin
        pod_bot_y_r <= MAX_Y_CNT + 1 + pod_height_w;
        pod_top_y_r <= MAX_Y_CNT + 1;
        pod_visible_w <= POD_H * PODSCALE ;
    end
    else begin
        // animate escape pod when player wins  
        if (gameState_i == MG_PLAYERWIN) begin 
            if(frameLoaded_w) begin
            // use the visible register to enable animating the escape pod exiting the top of the screen, where py_i = 0
                pod_visible_w <=    (pod_visible_w == 0) ? 0 :
                                    (pod_top_y_r == 0)   ? pod_visible_w - POD_SHIFT : 
                                                           pod_visible_w;
                if (pod_top_y_r == 0) begin 
                    pod_top_y_r <= 0;               
                end 
                else begin 
                    pod_top_y_r <= pod_top_y_r - POD_SHIFT;
                end 
                if (pod_bot_y_r == 0)
                    pod_bot_y_r <= 0;
                else 
                    pod_bot_y_r <= pod_bot_y_r - POD_SHIFT;
            end   
        end 
        else begin 
            pod_bot_y_r     <= MAX_Y_CNT + 1 + pod_height_w;
            pod_top_y_r     <= MAX_Y_CNT + 1;
            pod_visible_w   <= POD_H * PODSCALE ;       
        end 
    end 
end

assign pod_height_w = POD_H *PODSCALE; 
assign pod_col_w        = (px_i - POD_X)                       >> (PODSCALE>>1);
assign pod_row_w        = (py_i + pod_height_w - pod_bot_y_r)  >> (PODSCALE>>1);

assign pod_active_w    = (pod_color_w != GRN) && 
                          (px_i > POD_X)    && (px_i < POD_X + POD_W*PODSCALE) && 
                          ((py_i > (pod_bot_y_r - pod_visible_w)) && (py_i < pod_bot_y_r)) ? 1 : 0;
                          
assign pod_addr_w = {pod_row_w, pod_col_w}; 


//////////////////////////////////////////////////////////////////////////////////   
// DRAW RANDOMLY LOCATED STARS 
// CHANGING POSITIONS TO GIVE THE APPEARANCE OF 'TWINKLING'
// Use three 'random' number generators consisting of LFSRs to select star coordinates 
// from bank of numbers generated using Matlab's randi()
wire [9:0] star_x_w;
wire [8:0] star_y_w;  // x, y coordinates 
assign star_x_w = px_i[10:1];   // assign x and y to upper bits of pixel counters 
assign star_y_w = py_i[9:1];

reg [9:0] star_x_r [15:0];      // x bank
reg [8:0] star_y_r [15:0];      // y bank 
reg[6:0] star_toggle_x_r;  // rand toggle 
reg[4:0] star_toggle_y_r;  // rand toggle
reg[7:0] star_counter;      // timer to trigger the LFSRs 
reg star_active_r;              // active flag

initial begin 
    star_x_r[0]     = 141;
    star_x_r[1]     = 330;
    star_x_r[2]     = 185;
    star_x_r[3]     = 114;
    star_x_r[4]     = 126;
    star_x_r[5]     = 1;
    star_x_r[6]     = 133;
    star_x_r[7]     = 70;
    star_x_r[8]     = 215;
    star_x_r[9]     = 202;
    star_x_r[10]    = 121;
    star_x_r[11]    = 127;
    star_x_r[12]    = 101;
    star_x_r[13]    = 156;
    star_x_r[14]    = 237;
    star_x_r[15]    = 49;
      
    star_y_r[0]     = 181;
    star_y_r[1]     = 82;
    star_y_r[2]     = 40;
    star_y_r[3]     = 80;
    star_y_r[4]     = 51;
    star_y_r[5]     = 70;
    star_y_r[6]     = 162;
    star_y_r[7]     = 119;
    star_y_r[8]     = 112;
    star_y_r[9]     = 108;
    star_y_r[10]    = 7;
    star_y_r[11]    = 32;
    star_y_r[12]    = 113;
    star_y_r[13]    = 149;
    star_y_r[14]    = 171;
    star_y_r[15]    = 18;


    star_toggle_x_r  = 1;
    star_toggle_y_r  = 1;
    star_counter     = 1;
end 

always @(posedge clk100MHz_i) begin
    if(rst_i) begin 
        star_toggle_x_r  <= 1;
        star_toggle_y_r  <= 1;
        star_counter     <= 1;    
    end 
    else begin 
        if(frameLoaded_w) begin
    
            star_counter <= star_counter + 1;
            if(&star_counter[7:0]) begin 
                star_toggle_x_r   <= {star_toggle_x_r[5:0], star_toggle_x_r[6] ^ star_toggle_x_r[3]};
                star_toggle_y_r   <= {star_toggle_y_r[3:0], star_toggle_y_r[4] ^ star_toggle_y_r[2]};
            end     
        end     
                        // set active to true in a '+' shape to mimic a small star
        star_active_r <= (star_x_w == star_x_r[star_toggle_x_r[3:0]])   && (star_y_w == star_y_r[star_toggle_y_r[3:0]]-1)   ? 1 :
                         (star_x_w == star_x_r[star_toggle_x_r[3:0]]-1) && (star_y_w == star_y_r[star_toggle_y_r[3:0]])     ? 1 :
                         (star_x_w == star_x_r[star_toggle_x_r[3:0]])   && (star_y_w == star_y_r[star_toggle_y_r[3:0]])     ? 1 :
                         (star_x_w == star_x_r[star_toggle_x_r[3:0]]+1) && (star_y_w == star_y_r[star_toggle_y_r[3:0]])     ? 1 :
                         (star_x_w == star_x_r[star_toggle_x_r[3:0]])   && (star_y_w == star_y_r[star_toggle_y_r[3:0]]+1)   ? 1 :
                        // set active to true in a '+' shape to mimic a small star
                         (star_x_w == star_x_r[star_toggle_x_r[4:1]])   && (star_y_w == star_y_r[star_toggle_y_r[4:1]]-1)   ? 1 :
                         (star_x_w == star_x_r[star_toggle_x_r[4:1]]-1) && (star_y_w == star_y_r[star_toggle_y_r[4:1]])     ? 1 :
                         (star_x_w == star_x_r[star_toggle_x_r[4:1]])   && (star_y_w == star_y_r[star_toggle_y_r[4:1]])     ? 1 :
                         (star_x_w == star_x_r[star_toggle_x_r[4:1]]+1) && (star_y_w == star_y_r[star_toggle_y_r[4:1]])     ? 1 :
                         (star_x_w == star_x_r[star_toggle_x_r[4:1]])   && (star_y_w == star_y_r[star_toggle_y_r[4:1]]+1)   ? 1 :
                        // set active single pixels to mimic smaller stars 
                         (star_x_w == star_x_r[star_toggle_x_r[4:1]])   && (star_y_w == star_y_r[star_toggle_x_r[6:3]])     ? 1 :
                         (star_x_w == star_x_r[star_toggle_x_r[5:2]])   && (star_y_w == star_y_r[star_toggle_x_r[4:1]])     ? 1 :
                         (star_x_w == star_x_r[star_toggle_x_r[6:3]])   && (star_y_w == star_y_r[star_toggle_x_r[5:2]])     ? 1 :

                         (star_x_w == star_y_r[star_toggle_y_r[4:1]] + 16)  && (star_y_w == star_x_r[star_toggle_x_r[4:1]] + 16)     ? 1 :
                         (star_x_w == star_y_r[star_toggle_y_r[3:0]] + 32 ) && (star_y_w == star_x_r[star_toggle_x_r[5:2]] + 32)     ? 1 :
                         (star_x_w == star_y_r[star_toggle_y_r[4:1]] - 24)  && (star_y_w == star_x_r[star_toggle_x_r[6:3]] - 24)     ? 1 :
                         
                         (star_x_w == star_x_r[~star_toggle_x_r[3:0]])   && (star_y_w == star_y_r[~star_toggle_y_r[4:1]] + 16)   ? 1 :
                         
                         (star_x_w == star_y_r[star_toggle_x_r[3:0]])   && (star_y_w == star_x_r[star_toggle_x_r[4:1]])     ? 1 :
                         (star_x_w == star_x_r[star_toggle_x_r[5:2]])   && (star_y_w == star_y_r[~star_toggle_y_r[4:1]])    ? 1 : 
                        // drive one based on star_counter to toggle more frequently 
                         (star_x_w == star_x_r[star_counter[7:4]])      && (star_y_w == star_y_r[star_counter[7:4]])        ? 1 : 
                         (star_x_w == star_x_r[star_counter[6:3]])      && (star_y_w == star_y_r[star_counter[6:3]])        ? 1 :0;                      
    end

        
end 

//////////////////////////////////////////////////////////////////////////////////
// SUB-MODULES
//------------
//

// map controller
wire [(MAPMEM_BITS*(DISPLAY_COLS+1))-1:0] mapDataRAM_w;
wire[3:0] col_wire;

// debug wires 
wire[3:0]test_w; 
wire [11:0]test_w2;
wire[7:0] obj_wire;
//
MoonGameMapEngine MGME
               (.clk_i(clk100MHz_i), .rst_i(rst_i), 
                .disp_active_i(disp_active_i), 
                .fwd_i(fwd_i), .rvs_i(rvs_i),
                .moonROM_busy_i(moonROM_busy_w),
                .moonROM_ready_o(moonROM_ready_w),
                .moonROM_addr_i(moonROM_addr_w),
                .px_i(px_i), .py_i(py_i), 
                .collision_right_i(collision_right_w), 
                .collision_left_i(collision_left_w),
                .map_select_i(map_select_i),
                .map_disp_active(map_active_w), 
                .bg_active_o(bg_active_w),
                .frameLoaded_o(frameLoaded_w),
                .surfaceActive_o(surfaceActive_w), 
                .currColDisplay_o(currColDisplay_w),
                .abs_x_max_curr_o(abs_x_max_curr_w), 
                .abs_x0_curr_o(abs_x0_curr_w),
                .screenRefresh_i(screenRefresh_i),
				.mapDataRAM_o(mapDataRAM_w),
                .mapROM_current_bytes_o(mapROM_current_bytes_w),
                .endOfMap_o(endOfMap_o),
                .color_o(game_map_color_w));

MoonGamePlayerEngine MGPE
               (.clk_i(clk100MHz_i), .rst_i(rst_i), .fwd_i(fwd_i), .rvs_i(rvs_i), .jump(jump_i), .fire_i(mid_i),
                .surfaceActive_i(surfaceActive_w),
                //.mapDataRAM_i(mapDataRAM_w),
                .frameRefresh_i(frameLoaded_w), 
                .botLaser_active_i(botLaser_active_w),
                .gameState_i(gameState_i),
                .fire_o(player_fire_w),
                .player_x_o(player_x_w), .player_y_o(player_y_w),
                .player_dir_o(player_dir_w),
                .char_body(char_body_w), .grounded_o(grounded_w),
                .pix_x(px_i), .pix_y(py_i), .character_active_o(char_active_w),  
                .damage_display_o(damage_display_w),
                .color_o(char_color_w));

MoonGameCollisionDetection MGCD 
               (.clk_i(clk100MHz_i), .rst_i(rst_i), .fwd_i(fwd_i), .rvs_i(rvs_i), .player_active_i(char_active_w), 
                .frameRefresh_i(frameLoaded_w),
                .px_i(px_i), .py_i(py_i),
                .player_x_i(player_x_w), .player_y_i(player_y_w),
                .currColDisplay_i(currColDisplay_w),
                .mapDataRAM_i(mapDataRAM_w),
                .grounded_i(grounded_w),
                .player_col_r(col_wire), //.next_obj(obj_wire),
                .collision_right_o(collision_right_w), .collision_left_o(collision_left_w));
                //.surface_object_o(), .barrier_object_o());	
MoonGameProjectileManager MGPM
               (.clk_i(clk100MHz_i), .rst_i(rst_i), .fire_i(player_fire_w),
                .fwd_i(fwd_i), .rvs_i(rvs_i),
                .laserImpact_i(bot_damaged_w),
                .frameRefresh_i(frameLoaded_w), 
                .player_dir_i(player_dir_w),
                .player_x_i(player_x_w), .player_y_i(player_y_w),
                .bot_x_i(bot_x_w), .bot_y_i(bot_y_w),
                .bot_fire_i(bot_fire_w),
                .bot_dir_i(bot_dir_w),
                .pix_x(px_i), .pix_y(py_i),
                //.test_o(obj_wire),
                .playerLaser_active_o(playerLaser_active_w), //.test_o(test_w2),
                .botLaser_active_o(botLaser_active_w),
                .color_o(laser_color_w));
                
MoonbotController MMGBOT
               (.clk_i(clk100MHz_i), .rst_i(rst_i), .fire_i(player_fire_w),
                .fwd_i(fwd_i), .rvs_i(rvs_i),
                .frameRefresh_i(frameLoaded_w), 
                .player_dir_i(player_dir_w),
                .player_x_i(player_x_w), .player_y_i(player_y_w),
                .bot_x_o(bot_x_w), .bot_y_o(bot_y_w),
                .pix_x(px_i), .pix_y(py_i),
                .gameState_i(gameState_i),
                .mapROM_current_bytes_i(mapROM_current_bytes_w),
                .abs_x_max_curr_i(abs_x_max_curr_w), 
                .abs_x0_curr_i(abs_x0_curr_w),        
                .moonROM_busy_o(moonROM_busy_w),
                .moonROM_ready_i(moonROM_ready_w),
                .difficulty_sel_i(difficulty_sel_i),
                .moonROM_addr_o(moonROM_addr_w),    
                //.botaddr0(test_w2),
                .bot_damaged_i(bot_damaged_w),
                .bot_fire_o(bot_fire_w),
                .bot_dir_o(bot_dir_w),
                .moonbotActive_o(moonbotActive_w), .test_o(obj_wire),
                .color_o(moonbot_color_w)); 
// char controller

// text controller   
MoonGameTextController 
    MGTC (.clk_i(clk100MHz_i), .rst_i(rst_i), .px_i(px_i), .py_i(py_i),.gameState_i(gameState_i), .map_select_i(map_select_i), .difficulty_sel_i(difficulty_sel_i),
          .textActive_o(text_active_w), .color_o(text_color_w));
    
MoonGameLogo_rom MGLR (.clk_i(clk100MHz_i), .addr(logoAddr_w), .color_o(logo_color_w));
bg_moon_rom BGMR (.clk_i(clk100MHz_i), .addr(moon_addr_w), .color_o(moon_color_w));   
lifeMoon_rom LMR (.clk_i(clk100MHz_i), .addr(orb_addr_w), .color_o(orb_color_w));    
escapePod_rom EPR (.clk_i(clk100MHz_i), .addr(pod_addr_w), .color_o(pod_color_w));    
//////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////
// ASSIGN COLOR BASED ON ACTIVE GAME OBJECT
always@(*) begin
    color_r = BLACK;
    if(~disp_active_i) begin
        color_r = BLACK;
    end
    // DEBUG BITS /////////////////////////////////
    /*
    else if (px_i > 2 && px_i < 6 && py_i >2 && py_i < 6) begin 
        color_r = (test_w2) ? WHITE : RED;
    end    
    else if (px_i > 12 && px_i < 16 && py_i >2 && py_i < 6) begin 
        color_r = (playerLaser_active_w) ? WHITE : RED;
    end  
    else if (px_i > 2 && px_i < 6 && py_i >12 && py_i < 16) begin 
        color_r = (test_w[1] == TRUE) ? WHITE : RED;
    end    
    else if (px_i > 12 && px_i < 16 && py_i >12 && py_i < 16) begin 
        color_r = (test_w[0] == TRUE) ? WHITE : RED;
    end 
    //
    
    else if (px_i > 2 && px_i < 6 && py_i >24 && py_i < 28) begin 
        color_r = (test_w2[11] == TRUE) ? WHITE : RED;
    end    
    else if (px_i > 12 && px_i < 16 && py_i >24 && py_i < 28) begin 
        color_r = (test_w2[10] == TRUE) ? WHITE : RED;
    end  
    else if (px_i > 22 && px_i < 26 && py_i >24 && py_i < 28) begin 
        color_r = (test_w2[9] == TRUE) ? WHITE : RED;
    end    
    else if (px_i > 32 && px_i < 36 && py_i >24 && py_i < 28) begin 
        color_r = (test_w2[8] == TRUE) ? WHITE : RED;
    end 
    
    else if (px_i > 42 && px_i < 46 && py_i >24 && py_i < 28) begin 
        color_r = (test_w2[7] == TRUE) ? WHITE : RED;
    end    
    else if (px_i > 52 && px_i < 56 && py_i >24 && py_i < 28) begin 
        color_r = (test_w2[6] == TRUE) ? WHITE : RED;
    end  
    else if (px_i > 62 && px_i < 66 && py_i >24 && py_i < 28) begin 
        color_r = (test_w2[5] == TRUE) ? WHITE : RED;
    end    
    else if (px_i > 72 && px_i < 76 && py_i >24 && py_i < 28) begin 
        color_r = (test_w2[4] == TRUE) ? WHITE : RED;
    end 
    else if (px_i > 82 && px_i < 86 && py_i >24 && py_i < 28) begin 
        color_r = (test_w2[3] == TRUE) ? WHITE : RED;
    end    
    else if (px_i > 92 && px_i < 96 && py_i >24 && py_i < 28) begin 
        color_r = (test_w2[2] == TRUE) ? WHITE : RED;
    end  
    else if (px_i > 102 && px_i < 106 && py_i >24 && py_i < 28) begin 
        color_r = (test_w2[1] == TRUE) ? WHITE : RED;
    end    
    else if (px_i > 112 && px_i < 116 && py_i >24 && py_i < 28) begin 
        color_r = (test_w2[0] == TRUE) ? WHITE : RED;
    end
    */
    /*
    else if (px_i > 2 && px_i < 6 && py_i >36 && py_i < 40) begin 
        color_r = (obj_wire[7] == TRUE) ? WHITE : RED;
    end    
    else if (px_i > 12 && px_i < 16 && py_i >36 && py_i < 40) begin 
        color_r = (obj_wire[6] == TRUE) ? WHITE : RED;
    end  
    else if (px_i > 22 && px_i < 26 && py_i >36 && py_i < 40) begin 
        color_r = (obj_wire[5] == TRUE) ? WHITE : RED;
    end    
    else if (px_i > 32 && px_i < 36 && py_i >36 && py_i < 40) begin 
        color_r = (obj_wire[4] == TRUE) ? WHITE : RED;
    end 
    else if (px_i > 42 && px_i < 46 && py_i >36 && py_i < 40) begin 
        color_r = (obj_wire[3] == TRUE) ? WHITE : RED;
    end    
    else if (px_i > 52 && px_i < 56 && py_i >36 && py_i < 40) begin 
        color_r = (obj_wire[2] == TRUE) ? WHITE : RED;
    end  
    else if (px_i > 62 && px_i < 66 && py_i >36 && py_i < 40) begin 
        color_r = (obj_wire[1] == TRUE) ? WHITE : RED;
    end    
    else if (px_i > 72 && px_i < 76 && py_i >36 && py_i < 40) begin 
        color_r = (obj_wire[0] == TRUE) ? WHITE : RED;
    end     
    */
    if (px_i > 72 && px_i < 76 && py_i >36 && py_i < 40) begin 
        color_r = (obj_wire[0] == TRUE) ? GRN : RED;
    end 
    ///////////////////////////////////////////////////////////////////
    else if(text_active_w) begin
        color_r = text_color_w;
    end
    else if (gameState_i == MG_SPLASH_SCRN) begin
        color_r =   ((py_i < 16) && color_toggle)   ? LIGHT_GRN :
                    (py_i == 16 )                   ? LIGHT_GRN :
                    (py_i == 17 )                   ? LIGHT_GRN :
                    (py_i == 18 )                   ? LIGHT_GRN :
                    (py_i == 462)                   ? LIGHT_GRN :
                    (py_i == 463)                   ? LIGHT_GRN :
                    (py_i == 464)                   ? LIGHT_GRN :
                    ((py_i > 464) && color_toggle)  ? LIGHT_GRN :
                    logo_active_w                   ? logo_color_w : BLACK;
    end    
    else if (gameState_i == MG_MSG_SCRN) begin
        color_r =   moon_active_w                   ? moon_color_w : 
                    ((py_i < 16) && color_toggle)   ? LIGHT_GRN :
                    (py_i == 16 )                   ? LIGHT_GRN :
                    (py_i == 17 )                   ? LIGHT_GRN :
                    (py_i == 18 )                   ? LIGHT_GRN :
                    (py_i == 462)                   ? LIGHT_GRN :
                    (py_i == 463)                   ? LIGHT_GRN :
                    (py_i == 464)                   ? LIGHT_GRN :
                    ((py_i > 464) && color_toggle)  ? LIGHT_GRN : BLACK;
    end  
    else if (gameState_i == MG_LEVEL_TEXT) begin 
        color_r =   moon_active_w                   ? moon_color_w : 
                    ((py_i < 16) && color_toggle)   ? PURPLE :
                    (py_i == 16 )                   ? PURPLE :
                    (py_i == 17 )                   ? PURPLE :
                    (py_i == 18 )                   ? PURPLE :
                    (py_i == 462)                   ? PURPLE :
                    (py_i == 463)                   ? PURPLE :
                    (py_i == 464)                   ? PURPLE :
                    ((py_i > 464) && color_toggle)  ? PURPLE : BLACK;    
    end 
    else if (gameState_i == MG_PLAYERWIN) begin 
        color_r =  (moon_active_w && game_map_color_w == BLACK) ? moon_color_w : 
                    pod_active_w                                ? pod_color_w :                   
                  (~bg_active_w && star_active_r)               ? WHITE :                     
                  (!bg_active_w)                                ? game_map_color_w : 
                    bg_active_w                                 ? game_map_color_w : BLACK;
    end 
    else if(char_active_w) begin
        color_r = char_color_w;
    end
    else if(gameState_i == MG_PLAYERLOST || gameState_i == MG_GAMEOVER) begin 
        if (moon_active_w)
            color_r = moon_color_w;
  
        else if(py_i < animate_transition_counter_r)
            color_r = (logo_active_w && (logo_color_w != BLACK))? logo_color_w : 
                       color_toggle                             ? PURPLE : BLACK; // create a falling grid pattern that fills the screen
        else if (moonbotActive_w)
            color_r = moonbot_color_w;
        else if (~bg_active_w && star_active_r)  
            color_r = WHITE;           
        else 
            color_r = (map_active_w) ? game_map_color_w : BLACK;

    end 
    else if (moonbotActive_w) begin 
        color_r = moonbot_color_w;
    end    

    else if ((gameState_i == MG_PLAY_LEVEL)  ||
             (gameState_i == MG_PLAY_LEVEL_2) ||
             (gameState_i == MG_PLAY_LEVEL_3)) begin
        color_r =  playerLaser_active_w                         ? laser_color_w :
                   botLaser_active_w                            ? laser_color_w :
                   (moon_active_w && game_map_color_w == BLACK) ? moon_color_w : 
                   (~bg_active_w && star_active_r)              ? WHITE : 
                   map_active_w                                 ? game_map_color_w : 
                   orb_active_w                                 ? orb_color_w : 
                   moon_border_w                                ? WHITE :BLACK;
    end
    else if (gameState_i == MG_LEVEL_TRANSITION) begin 
        
        if(py_i < animate_transition_counter_r)
            color_r = color_toggle  ? PURPLE : BLACK; // create a falling grid pattern that fills the screen    
        else if (moonbotActive_w)
            color_r = moonbot_color_w;
        else if (~bg_active_w && star_active_r)  
            color_r = WHITE;           
        else 
            color_r = (map_active_w) ? game_map_color_w : BLACK;
    end 
    else begin
        color_r = BLACK;
    end
end

// animate screen transitions
always @(posedge clk100MHz_i) begin
    if (rst_i) begin
        animate_transition_counter_r <= 0;
        color_toggle <= 0;
    end
    else begin
        color_toggle = (py_i[0]| px_i[0]) + 1;
        if ((damage_display_w == 0) || (gameState_i == MG_PLAYERWIN) || 
            (gameState_i == MG_LEVEL_TRANSITION) || (gameState_i == MG_LEVEL_TEXT)) begin 
            if(frameLoaded_w) begin
                //if (logoShift_r[0]) begin 
                    if (animate_transition_counter_r >=  MAX_Y_CNT)
                        animate_transition_counter_r <= MAX_Y_CNT;
                    else 
                        animate_transition_counter_r <= animate_transition_counter_r + 3;
                //end        
            end   
        end
        else   
            animate_transition_counter_r <= 0;
    end 
end  

assign moon_border_w = ( (star_x_w > ((moonTextX/2)-2)) && (star_x_w < (moonTextX/2 + 8*3+3)) &&
                        ((star_y_w == ((moonTextY/2)-1)) || (star_y_w == ((moonTextY/2)+ 8)))) ? 1 :
                        ((star_x_w == moonTextX/2-2) || (star_x_w == moonTextX/2 + 8*3 + 3)) && 
                        ((star_y_w > moonTextY/2-1)  &&  (star_y_w < moonTextY/2 + 8)) ? 1 : 0;
assign ready_next_o = (animate_transition_counter_r == MAX_Y_CNT) ? TRUE : FALSE;

assign damage_o = damage_display_w;

assign moonROM_busy_o = moonROM_busy_w;

assign color_o = color_r;

endmodule