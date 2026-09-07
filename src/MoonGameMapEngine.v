`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/05/2025 07:20:55 PM
// Design Name: 
// Module Name: MoonGameMapEngine
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: Runs on 100 MHz clock.
//
//              Game map information is stored in 32 bit words where each word represents 
//              a 'map column' 64 pixels wide, split into 4 levels, each 64 pixels high.
//              Using this scheme, each 8 bit byte of the word is used to represent a 
//              64x64 pixel Object to be drawn on the screen. This is further divided into 
//              16 tiles of 16x16 pixels each. Each tile of the 64x64 column/level square is
//              addressed to determine which tile to display based on the map Object read from memory - 
//              see OBJECT TILE 'ADDRESSES' section of the code.
//              
//              Map imagery is stored as 16x16 pixel tiles. 
//
//              There are 10 map columns visible when centered and 11 visible
//              when off-center due to scrolling.  
//              A series of counters manages the scrolling, which is also subject to 'enable' 
//              signals based on collision or the bookends formed by the start and end of the map. 
//              
//              
//
//                              SCREEN
//            0,0________________________________________
//              |                                        |  
//              | COL 0 | COL 1 | COL 2 |        | COL 9 |  
//              |                                |       |
//              |       |       |       |        |       |
//              |                                |       |
//              |_______|_______|_______|... ... |_______|
//              | LVL 3 | LVL 3 | LVL 3 |        | LVL 3 |
//              |_______|_______|_______|        |_______|                            
//              | LVL 2 | LVL 2 | LVL 2 |        | LVL 2 |                                              
//              |_______|_______|_______|        |_______|                             
//              | LVL 1 | LVL 1 | LVL 1 |        | LVL 1 |                             
//              |_______|_______|_______|        |_______|                      
//              | LVL 0 | LVL 0 | LVL 0 |        | LVL 0 |                             
//              |_______|_______|_______|________|_______|
//           0, 479   
//              
//              y-coordinates for LVL 0 - 3 are defined in MoonGameMapParams.v 
//
//              
//              This module also parses out values, based on the current object, 
//              to be used elsewhere in the design for determining when the player is on 
//              the 'ground', when a surface should act as a barrier or not, etc. 
//
//              Each time the game begins a new level, the MOON BOT CONTROLLER module temporarily
//              takes control of the map roms to determine the starting addresses for all the bots
//              in the level. 
//
//
// Dependencies: 
// 
// Revision:    Revised from 'map_engine.v'
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////
//`include "MoonGameMapParams.v"

module MoonGameMapEngine #(
                            `include "MoonGameMapParams.v"
                            ,
                            `include "MoonGameParams.v"
                           )
    (
    input clk_i, rst_i,
    input fwd_i, rvs_i, 
          screenRefresh_i, disp_active_i, 
          moonROM_busy_i,                       // control signal from moon bot module 
    input [MAP_MEM_SIZE-1:0] moonROM_addr_i,    // address to be read by moon bot module 
    input [10:0] px_i, py_i,                    // pixel addresses  
    input collision_right_i, collision_left_i,  // player has collided with a solid map object 
    input [2:0] map_select_i,                   // current map to read 
    output map_disp_active, frameLoaded_o, moonROM_ready_o, endOfMap_o, bg_active_o,
    output [3:0] surfaceActive_o,               // send to player engine to determine if player is on ground 
    output [3:0]currColDisplay_o,               // send to collision detection module 
	output [(MAPMEM_BITS*(DISPLAY_COLS+1))-1:0] mapDataRAM_o,   // send map RAM to collision detection module
    output [3:0] mapROM_current_bytes_o,        // send to moon bot module 
    output[MAP_X_ABS_BITS-1:0]abs_x_max_curr_o, 
                              abs_x0_curr_o,    
    output [11:0] color_o
    );

//////////////////////////////////////////////////////////////////////////////////
// PLAYER CONTROLS 
wire fwd_w, fwd_en, rvs_w, rvs_en;   

assign fwd_w = !rvs_i && fwd_i && fwd_en ? 1 : 0;
assign rvs_w = !fwd_i && rvs_i && rvs_en ? 1 : 0;  
//////////////////////////////////////////////////////////////////////////////////
// DISPLAY SIGNALS 

// tile display 
wire[11:0]map_tile_color, bg_tile_color_w;      
reg screenRefreshPrev_r; 
wire endOfFrame_w;                                     // one-shot pulse at end of display region 
               
// 'x' pixel counters          
wire [9:0]  disp_col_counter_w;                        // use to track which column is displayed
wire[3:0]   currColDisplay_w;                          // column currently being displayed, cols 0-10    
reg[5:0]    scroll_x_count_r = 0;                      // count of how many pixels the display has shifted - rolls over after 63 - scroll_x_increment

// value of the leftmost and rightmost pixels on the screen - incremented/decremented as needed as the player goes through the level 
reg[MAP_X_ABS_BITS-1:0] abs_x_max_curr_r  = MAX_X_CNT, // right side
                        abs_x0_curr_r     = 0;         // left side 
wire map_region_w;                                     // flag to indicate that the screen is in the LEVEL0-LEVEL3 region (map is displayed) 
wire endOfMap_w;   

//////////////////////////////////////////////////////////////////////////////////
// pack the output with contents of RAM
reg [MAPMEM_BITS-1:0] mapDataRAM_r[0:DISPLAY_COLS];
assign mapDataRAM_o = {mapDataRAM_r[10],mapDataRAM_r[9],mapDataRAM_r[8],
                       mapDataRAM_r[7], mapDataRAM_r[6],mapDataRAM_r[5],
                       mapDataRAM_r[4], mapDataRAM_r[3],mapDataRAM_r[2],
                       mapDataRAM_r[1], mapDataRAM_r[0]};
//////////////////////////////////////////////////////////////////////////////////
// OBJECT TILE 'ADDRESSES':
//          
//       OBJECT = 64x64 pixels-> 16 16x16 pixel tiles    
//     
//      64 x 64
//      ---------------------
//      | 0  | 1  | 2  | 3  |   
//      ---------------------
//      | 4  | 5  | 6  | 7  |
//      ---------------------
//      | 8  | 9  | 10 | 11 |
//      ---------------------
//      | 12 | 13 | 14 | 15 |
//      ---------------------
// objectTile_w is assigned values 0-15 for the tile address within an object. 
//
// Based on the value of objectTile_w, one or more of several 1-bit wires will be 
// set to true, which are named corresponding to their position within the object.
//
// This is to simplify the object constructor, which uses these 'positional categories',
// i.e. CENTER_TOP, to assign a tile offset/rotation. The tile offset determines 
// which tile is read from the ROM 
//
//

wire [5:0]  map_col_x_cnt;
reg[5:0]    map_col_x_cnt_prev = 0;

wire[10:0]  py_offset_w;                            // use py_i to generate row coordinates, offset by LEVEL3 pixels
assign      py_offset_w = py_i - LEVEL3;

wire[1:0]   objectRow_w, objectCol_w;
assign      objectRow_w  = py_offset_w[5:4];        // row 0 - 3
assign      objectCol_w  = map_col_x_cnt[5:4];      // col 0 - 3

wire[3:0] objectTile_w;                             // tiles 0 - 15
assign    objectTile_w = {objectRow_w, objectCol_w};// {y, x}

// positional categories of object tiles - these are the 'addresses' for each tile within an object
wire CENTER_TOP_w, 
     TOP_ROW_w, 
     LEFT_CORNER_w, 
     RIGHT_CORNER_w, 
     LEFT_SIDE_w, 
     RIGHT_SIDE_w, 
     LWR_LEFT_w, 
     LWR_MID_w, 
     LWR_RIGHT_w;
assign CENTER_TOP_w     = (objectTile_w == 1) ||  
                          (objectTile_w == 2)   ? 1 : 0;
assign TOP_ROW_w        = objectRow_w  == 0     ? 1 : 0;
assign LEFT_CORNER_w    = objectTile_w == 0     ? 1 : 0;
assign RIGHT_CORNER_w   = objectTile_w == 3     ? 1 : 0;
assign LEFT_SIDE_w      = objectCol_w  == 0     ? 1 : 0;
assign RIGHT_SIDE_w     = objectCol_w  == 3     ? 1 : 0; 
assign LWR_LEFT_w       = (objectCol_w  == 0) &&
                          (objectRow_w > 0)     ? 1 : 0;
assign LWR_RIGHT_w      = (objectCol_w  == 3) &&
                          (objectRow_w > 0)     ? 1 : 0;
assign LWR_MID_w        = (objectRow_w > 0) &&
                          (objectCol_w > 0) &&
                          (objectCol_w < 3)     ? 1 : 0;

//////////////////////////////////////////////////////////////////////////////////
// OBJECT CONSTRUCTOR
// assign display tile and orientation based on current map object

localparam FILL_OFFSET      = 0,
           CORNER_OFFSET    = 16,
           FLAT_OFFSET      = 32,
           CUBE_OFFSET      = 48;  

// display tile addressing
reg[5:0]    tile_y_romOffset;        // choose which tile to read
wire[3:0]   tile_col_w; 
wire[5:0]   tile_row_w;
wire[9:0]  tile_addr_w;
reg[9:0]   tile_addr_r = 0, 
            tile_addr_set_r;
reg         emptyTile_r = 0;
reg         blackTile_r = 0;

// object wires 
wire[OBJECT_BITS-1:0] currentObject_w;
wire [1:0]            activeLevel_w;
assign activeLevel_w = ~py_offset_w[7:6];    // levels 0 - 3, 3 is highest so invert the value

// the 'object' parameters corresponding to the values of currentObject_w, i.e. FLAT_O, LEFT_CORNER_O, etc., are defined in MoonGameMapParams.v
assign currentObject_w = activeLevel_w == 3 ? {mapDataRAM_r[currColDisplay_w][31:25] , 1'b0}:   // lowest bit indicates moonbot, disregard
                         activeLevel_w == 2 ? {mapDataRAM_r[currColDisplay_w][23:17] , 1'b0}:   // lowest bit indicates moonbot, disregard   
                         activeLevel_w == 1 ? {mapDataRAM_r[currColDisplay_w][15:9]  , 1'b0}:   // lowest bit indicates moonbot, disregard
                         activeLevel_w == 0 ? {mapDataRAM_r[currColDisplay_w][7:1]   , 1'b0}:   // lowest bit indicates moonbot, disregard
                         EMPTY_O;  
                         
// OBJECT CONSTRUCTOR LOGIC 
always @(*) begin
    // clear registers by default
    emptyTile_r  = 0;
    tile_addr_r = 0;
    tile_y_romOffset = FILL_OFFSET;
    blackTile_r = 0;
    
    case(currentObject_w)
        ////////////////////////////////////////
        FLAT_O : begin
            if (TOP_ROW_w) begin
                tile_y_romOffset = FLAT_OFFSET;      
            end
            else begin
                tile_y_romOffset = FILL_OFFSET;
            end  
            tile_addr_r = {(tile_y_romOffset + tile_row_w), tile_col_w};                     
        end
        ////////////////////////////////////////
        LEFT_CORNER_O : begin
            if (LEFT_CORNER_w) begin
                tile_y_romOffset = CORNER_OFFSET;
                tile_addr_r = {(tile_y_romOffset + tile_row_w),  tile_col_w};
            end
            else if(TOP_ROW_w) begin
                tile_y_romOffset = FLAT_OFFSET;
                tile_addr_r = {(tile_y_romOffset + tile_row_w), tile_col_w};           
            end
            else if (LWR_LEFT_w) begin
                tile_y_romOffset = FLAT_OFFSET;           
                tile_addr_r = {(tile_y_romOffset + {1'b0,  tile_col_w}), ~tile_row_w[3:0]}; // rotate tile 90 degrees left
            end
            else begin
                tile_y_romOffset = FILL_OFFSET;
                tile_addr_r = {tile_row_w, tile_col_w};
            end        
        end     
        //////////////////////////////////////// 
        RIGHT_CORNER_O : begin
            if (RIGHT_CORNER_w) begin
                tile_y_romOffset = CORNER_OFFSET;
                tile_addr_r = {(tile_y_romOffset + tile_row_w),  ~tile_col_w};
            end
            else if(TOP_ROW_w) begin
                tile_y_romOffset = FLAT_OFFSET;
                tile_addr_r = {(tile_y_romOffset + tile_row_w), tile_col_w};           
            end
            else if (LWR_RIGHT_w) begin
                tile_y_romOffset = FLAT_OFFSET;           
                tile_addr_r = {(tile_y_romOffset + {1'b0, ~tile_col_w}),  tile_row_w[3:0]}; // rotate 90 right
            end
            else begin
                tile_y_romOffset = FILL_OFFSET;
                tile_addr_r = {tile_row_w, tile_col_w};
            end
        end   
        ////////////////////////////////////////         
        LEFT_EDGE_O : begin
            if (LEFT_SIDE_w) begin
                tile_y_romOffset = FLAT_OFFSET;           
                tile_addr_r = {(tile_y_romOffset + {1'b0,  tile_col_w}), ~tile_row_w[3:0]}; // rotate tile 90 degrees left
            end
            else begin
                tile_y_romOffset = FILL_OFFSET;
                tile_addr_r = {tile_row_w, tile_col_w};           
            end           
        end   
        ////////////////////////////////////////         
        RIGHT_EDGE_O : begin
            if (RIGHT_SIDE_w) begin
                tile_y_romOffset = FLAT_OFFSET;           
                tile_addr_r = {(tile_y_romOffset + {1'b0, ~tile_col_w}),  tile_row_w[3:0]}; // rotate 90 right
            end
            else begin
                tile_y_romOffset = FILL_OFFSET;
                tile_addr_r = {tile_row_w, tile_col_w};           
            end       
        end
        ////////////////////////////////////////
        HILL_O : begin
            if (LEFT_CORNER_w) begin
                tile_y_romOffset =  CORNER_OFFSET;
                tile_addr_r = {(tile_y_romOffset + tile_row_w),  tile_col_w};
            end
            else if (RIGHT_CORNER_w) begin
                tile_y_romOffset = CORNER_OFFSET;
                tile_addr_r = {(tile_y_romOffset + tile_row_w),  ~tile_col_w};
            end            
            else if(TOP_ROW_w) begin
                tile_y_romOffset =  FLAT_OFFSET;
                tile_addr_r = {(tile_y_romOffset + tile_row_w), tile_col_w};          
            end
            else if (LWR_LEFT_w) begin
                tile_y_romOffset = FLAT_OFFSET;           
                tile_addr_r = {(tile_y_romOffset + {1'b0,  tile_col_w}), ~tile_row_w[3:0]}; // rotate tile 90 degrees left
            end
            else if (LWR_RIGHT_w) begin
                tile_y_romOffset = FLAT_OFFSET;           
                tile_addr_r = {(tile_y_romOffset + {1'b0, ~tile_col_w}),  tile_row_w[3:0]}; // rotate 90 right
            end                      
            else begin
                tile_y_romOffset = FILL_OFFSET;
                tile_addr_r = {tile_row_w, tile_col_w};
            end                 
        end
        ////////////////////////////////////////
        PLATFORM_O : begin
            if (TOP_ROW_w) begin
                tile_y_romOffset = CUBE_OFFSET;    
                tile_addr_r = {(tile_row_w + tile_y_romOffset), tile_col_w};                 
            end
            else begin 
                emptyTile_r = 1;      
            end
        end
        ////////////////////////////////////////
        FILL_O : begin
            tile_y_romOffset = FILL_OFFSET;  
            tile_addr_r = {(tile_y_romOffset + tile_row_w), tile_col_w};
                
        end
        ////////////////////////////////////////
        EMPTY_O : begin 
            emptyTile_r = 1;

        end    
        ////////////////////////////////////////
        CUBE_O : begin 
            tile_y_romOffset = CUBE_OFFSET;    
            tile_addr_r      = {(tile_row_w + tile_y_romOffset), tile_col_w};          
        end 
        ////////////////////////////////////////
        COL_O : begin 
            if (LEFT_SIDE_w) begin
                tile_y_romOffset = FLAT_OFFSET;           
                tile_addr_r = {(tile_y_romOffset + {1'b0,  tile_col_w}), ~tile_row_w[3:0]}; // rotate tile 90 degrees left
            end
            else if (RIGHT_SIDE_w) begin
                tile_y_romOffset = FLAT_OFFSET;           
                tile_addr_r = {(tile_y_romOffset + {1'b0, ~tile_col_w}),  tile_row_w[3:0]}; // rotate 90 right
            end
            else begin
                tile_y_romOffset = FILL_OFFSET;
                tile_addr_r = {tile_row_w, tile_col_w};           
            end         
        end 
        ////////////////////////////////////////
        VOID_O : begin 
            if (LEFT_CORNER_w) begin
                blackTile_r = 0; 
                tile_y_romOffset = FILL_OFFSET;
                tile_addr_r = {tile_row_w, tile_col_w}; 
            end
            else if (RIGHT_CORNER_w) begin
                blackTile_r = 0; 
                tile_y_romOffset = FILL_OFFSET;
                tile_addr_r = {tile_row_w, tile_col_w}; 
            end        
            else 
                blackTile_r = 1; 
        end
        ////////////////////////////////////////    
        default :
            emptyTile_r = 1;
         
    endcase
end
                   
assign tile_col_w = map_col_x_cnt[3:0];
assign tile_row_w = py_offset_w[3:0];// + tile_y_romOffset;//tile_y_cnt; 
assign tile_addr_w = tile_addr_set_r;

// IF OBJECTS IN CURRENT COLUMN ARE ACTIVE SURFACES (WALKABLE) SET BITS TO 1 
// FILL_O IS ALL 1'S, SO CHECK THAT CONDITION FIRST

assign surfaceActive_o[3] = (mapDataRAM_r[currColDisplay_w][31:24] == FILL_O) ? 0 : 
                            (mapDataRAM_r[currColDisplay_w][31:24] == VOID_O) ? 0 :
                                                                                |((mapDataRAM_r[currColDisplay_w][31:24] & SURFACE_ACT));
assign surfaceActive_o[2] = (mapDataRAM_r[currColDisplay_w][23:16] == FILL_O) ? 0 : 
                            (mapDataRAM_r[currColDisplay_w][23:16] == VOID_O) ? 0 :                    
                                                                                |((mapDataRAM_r[currColDisplay_w][23:16] & SURFACE_ACT));
assign surfaceActive_o[1] = (mapDataRAM_r[currColDisplay_w][15:8]  == FILL_O) ? 0 : 
                            (mapDataRAM_r[currColDisplay_w][15:8]  == VOID_O) ? 0 :
                                                                                |((mapDataRAM_r[currColDisplay_w][15:8]  & SURFACE_ACT));
assign surfaceActive_o[0] = (mapDataRAM_r[currColDisplay_w][7:0]   == FILL_O) ? 0 : 
                            (mapDataRAM_r[currColDisplay_w][7:0]   == VOID_O) ? 0 :
                                                                                |((mapDataRAM_r[currColDisplay_w][7:0]   & SURFACE_ACT));

/*  if more objects are created, it may make sense to check against individual object values 
    rather than relying on the SURFACE_ACT mask (defined in MoonGameMapParams.v)
assign surfaceActive_o[3] = (mapDataRAM_r[currColDisplay_w][31:24]  == FLAT_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][31:24]  == LEFT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][31:24]  == RIGHT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][31:24]  == HILL_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][31:24]  == PLATFORM_O) ? 1 : 0;
assign surfaceActive_o[2] = (mapDataRAM_r[currColDisplay_w][23:16]  == FLAT_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][23:16]  == LEFT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][23:16]  == RIGHT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][23:16]  == HILL_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][23:16]  == PLATFORM_O) ? 1 : 0;                           
assign surfaceActive_o[1] = (mapDataRAM_r[currColDisplay_w][15:8]   == FLAT_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][15:8]   == LEFT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][15:8]   == RIGHT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][15:8]   == HILL_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][15:8]   == PLATFORM_O) ? 1 : 0;
assign surfaceActive_o[0] = (mapDataRAM_r[currColDisplay_w][7:0]    == FLAT_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][7:0]    == LEFT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][7:0]    == RIGHT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][7:0]    == HILL_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_w][7:0]    == PLATFORM_O) ? 1 : 0;

*/
//////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////
// frame loading states - each refresh of the screen is considered a 'frame' 
localparam INIT_WAIT_ST  = 3'b000,
           DISP_FRAME_ST = 3'b001,
           SCROLL_INCR_ST= 3'b010,
           MEM_INC_ST    = 3'b011,
           LOAD_RAM_ST   = 3'b100,
           EOF_WAIT_ST   = 3'b101;
           
reg [2:0] frame_st_r = INIT_WAIT_ST, 
          frameNext_st_r;
          
// RAM loading states 
localparam  RAM_IDLE    = 4'b0000,
            RAM_READY   = 4'b0001,
            RAM_LOADING = 4'b0010,
            RAM_READ    = 4'b0011,
            RAM_DONE    = 4'b0100;
            
reg[3:0] ramLoadState = RAM_READY;
reg[3:0] loadingAddrOffset_r = 0;   // loading offset from mapRAM_tail_r by 0-10

wire[MAPMEM_BITS-1:0] map_ROM_1_w,
                      map_ROM_2_w,
                      map_ROM_3_w,
                      map_ROM_data_w;
reg [MAPMEM_BITS-1:0] mapRAM_tail_r = 0, 
                      mapRAM_head_r = 10;

wire[MAP_MEM_SIZE-1:0] mapCurrMemAddr_w;
assign mapCurrMemAddr_w = moonROM_busy_i == TRUE ?  moonROM_addr_i :                        // moon bot controller gets initial control to read the ROM
                                                    mapRAM_tail_r + loadingAddrOffset_r;    // else read the ROM for gameplay 
                  
//////////////////////////////////////////////////////////////////////////////////
// MAP ROMS
//////////////////////////////////////////////////////////////////////////////////
   
// tile rom
gnd_tile_rom MR2 (.clk_i(clk_i), .addr(tile_addr_w), .color_o(map_tile_color));  
// map 1
map_rom         #(.ADDR_SIZE(MAP_MEM_SIZE), .MEM_SIZE(MAPMEM_BITS))
      MOON_MAP (.clk_i(clk_i), .mem_addr_i(mapCurrMemAddr_w), .map_mem_data_o(map_ROM_1_w));
// map 2      
map_level_2_rom #(.ADDR_SIZE(MAP_MEM_SIZE), .MEM_SIZE(MAPMEM_BITS))
      MOON_MAP_1 (.clk_i(clk_i), .mem_addr_i(mapCurrMemAddr_w), .map_mem_data_o(map_ROM_2_w));
// map 3 
map_level_3_rom #(.ADDR_SIZE(MAP_MEM_SIZE), .MEM_SIZE(MAPMEM_BITS))
      MOON_MAP_2 (.clk_i(clk_i), .mem_addr_i(mapCurrMemAddr_w), .map_mem_data_o(map_ROM_3_w));   

// mux the ROM data based on selected map       
assign map_ROM_data_w = (map_select_i == 0) ? map_ROM_1_w :
                        (map_select_i == 1) ? map_ROM_2_w : map_ROM_3_w;
                         
//////////////////////////////////////////////////////////////////////////////////
// map column counter // 
// default count is 0-9
assign map_col_x_cnt        = px_i[5:0] + scroll_x_count_r; // 0-63
assign disp_col_counter_w   = px_i[9:0] + scroll_x_count_r;
assign currColDisplay_w     = disp_col_counter_w[9:6];

//////////////////////////////////////////////////////////////////////////////////
// X-COORDINATE MANAGER 
// 
// manage incrementing or decrementing the absolute x-pixel count based on user input (fwd 
// or rvs) at the end of each frame (each time the x and y pixel input counters reach the 
// end of the visible area)
// 
// the absolute x-coordinates are in turn used to increment/decrement the head/tail address regs 
// of the map RAM. The map RAM contains the data for all columns currently being displayed 
always @ (posedge clk_i) begin 
    if(rst_i) begin   
    // load default values 
        frame_st_r              <= INIT_WAIT_ST;
        scroll_x_count_r        <= 0;     
        mapRAM_tail_r           <= 0;
        mapRAM_head_r           <= 10;
        screenRefreshPrev_r     <= 0;
        abs_x0_curr_r           <= 0;
        abs_x_max_curr_r        <= MAX_X_CNT;
    end 
    else begin
        screenRefreshPrev_r     <= screenRefresh_i;
        tile_addr_set_r         <= tile_addr_r;
        case (frame_st_r) 
            INIT_WAIT_ST : begin 
            // initial buffer state 
                frame_st_r      <= DISP_FRAME_ST;   
            end 
            ////////////////////////////////////////
            DISP_FRAME_ST : begin 
            // wait until end of frame to process regs 
                if(endOfFrame_w) 
                    frame_st_r  <= SCROLL_INCR_ST; 
                else 
                    frame_st_r  <= DISP_FRAME_ST;                                 
            end 
            ////////////////////////////////////////
            SCROLL_INCR_ST : begin 
            // increment scroll and abs address counters 
                if (fwd_w) begin     
                    scroll_x_count_r <= scroll_x_count_r + SCROLL_X_INCR;   
                    abs_x_max_curr_r <= abs_x_max_curr_r + SCROLL_X_INCR; 
                    abs_x0_curr_r    <= abs_x0_curr_r + SCROLL_X_INCR;
                end 
                else if (rvs_w) begin          
                    scroll_x_count_r <= scroll_x_count_r - SCROLL_X_INCR;  
                    abs_x_max_curr_r <= abs_x_max_curr_r - SCROLL_X_INCR;
                    abs_x0_curr_r    <= abs_x0_curr_r    - SCROLL_X_INCR;
                end 
                else begin 
                    scroll_x_count_r <= scroll_x_count_r;
                    abs_x_max_curr_r <= abs_x_max_curr_r; 
                    abs_x0_curr_r    <= abs_x0_curr_r;    
                end     
                    
                frame_st_r <= MEM_INC_ST;
            end 
            ////////////////////////////////////////
            MEM_INC_ST : begin 
            // increment mem address if conditions are valid 
                if ((scroll_x_count_r == (COL_WIDTH - SCROLL_X_INCR)) && rvs_w) begin // was 0
                    mapRAM_tail_r <= mapRAM_tail_r - 1;
                    mapRAM_head_r <= mapRAM_head_r - 1;
                end
                else if ((scroll_x_count_r == (0)) && fwd_w) begin
                    mapRAM_tail_r <= mapRAM_tail_r + 1;
                    mapRAM_head_r <= mapRAM_head_r + 1;
                end
                else begin
                    mapRAM_tail_r <= mapRAM_tail_r;    
                    mapRAM_head_r <= mapRAM_head_r;    
                end
                
                frame_st_r <= LOAD_RAM_ST;
            end 
            ////////////////////////////////////////
            LOAD_RAM_ST : begin 
            // trigger the ramLoadState block to begin refreshing the RAM 
                frame_st_r <= EOF_WAIT_ST;
            end 
            ////////////////////////////////////////
            EOF_WAIT_ST : begin 
            // end of frame wait state
                if(px_i == MAX_X_CNT && py_i == MAX_Y_CNT) 
                    frame_st_r <= DISP_FRAME_ST;
                else 
                    frame_st_r <= EOF_WAIT_ST;
            end 
            ////////////////////////////////////////
            default : begin 
                frame_st_r <= INIT_WAIT_ST;
            end             
        endcase 
    end 
end     

assign endOfFrame_w = (screenRefresh_i & ~screenRefreshPrev_r) ? TRUE : FALSE;  // one-shot pulse driven by screenRefresh signal   

reg frameLoaded_r = 0;
assign frameLoaded_o = frameLoaded_r;

// refresh RAM contents by incrementing the loadingAddrOffset_r register 
always @(posedge clk_i) begin 
    if(rst_i) begin
        ramLoadState                             <= RAM_READY;  
        loadingAddrOffset_r                      <= 0;    
        frameLoaded_r                            <= FALSE;
    end
    else begin 
        case(ramLoadState)
            ////////////////////////////////////////
            RAM_IDLE : begin
                frameLoaded_r                    <= FALSE;            
                if((frame_st_r == LOAD_RAM_ST) && 
                   (moonROM_busy_i == FALSE))                
                    ramLoadState                 <= RAM_READY;                   
                else 
                    ramLoadState                 <= RAM_IDLE;
                loadingAddrOffset_r              <= 0;                    
            end 
            ////////////////////////////////////////
            RAM_READY : begin 
                // buffer state 
                loadingAddrOffset_r              <= loadingAddrOffset_r;
                ramLoadState                     <= RAM_READ;
            end         
            ////////////////////////////////////////
            RAM_LOADING : begin      
                if(loadingAddrOffset_r == 10) begin 
                    ramLoadState                 <= RAM_DONE;
                end 
                else begin 
                    loadingAddrOffset_r          <= loadingAddrOffset_r + 1;               
                    ramLoadState                 <= RAM_READY;            
                end 
            end
            ////////////////////////////////////////
            RAM_READ : begin//
                loadingAddrOffset_r               <= loadingAddrOffset_r;
                ramLoadState                      <= RAM_LOADING;       
                mapDataRAM_r[loadingAddrOffset_r] <= map_ROM_data_w;            
            end 
            ////////////////////////////////////////
            RAM_DONE : begin
                frameLoaded_r                     <= TRUE;            
                loadingAddrOffset_r               <= 0;
                ramLoadState                      <= RAM_IDLE;
            end 
            ////////////////////////////////////////
            default : begin 
                frameLoaded_r                     <= FALSE;
                loadingAddrOffset_r               <= 0;
                ramLoadState                      <= RAM_IDLE;        
            end   
        endcase

    end
end
//////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////
// ROM CONTROL UNIT
// 
// each time the game begins a new level, the MOON BOT CONTROLLER module temporarily
// takes control of the map roms to determine the starting addresses for all the bots
// in the level. 
reg moonROM_ready_r;
// ROM handshake 
always @(posedge clk_i) begin 
    if(rst_i) begin
        moonROM_ready_r <= FALSE;
    end
    else begin
        if(moonROM_busy_i) 
            moonROM_ready_r <= TRUE;  
        else
            moonROM_ready_r <= FALSE; 
    end
end    

// signal that the map is ready to be read by the moon bot module 
assign moonROM_ready_o = moonROM_ready_r; 
// export the 0 bit from each byte to the BOT CONTROLLER module 
assign mapROM_current_bytes_o = {map_ROM_data_w[24],map_ROM_data_w[16],map_ROM_data_w[8],map_ROM_data_w[0]};  
//////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////
// BACKGROUND DISPLAY
wire bg_region_w;
wire[5:0] bg_tile_y_offset_w;   // 0 - 63
wire[4:0] bg_x_pixel_w;         // 0 - 31 
wire[5:0] bg_y_pixel_w;         // 0 - 63
wire[10:0] bg_tile_addr_w;      // 0 - max tile addr

///////////////////////////////////
assign bg_region_w = (py_i > (BG_START_Y - 1)) && disp_active_i ? 1 : 0;                // set high when below BG_START and in visible region
assign bg_x_pixel_w = (bg_region_w) ? px_i[4:0] + scroll_x_count_r[5:1] : 
                      scroll_x_count_r[5:1];


assign bg_tile_y_offset_w = bg_region_w && (py_i < (BG_START_Y + BG_TILE_XY)) ? 32 : 0; // offset rom row for first 32 pixels of bg region

assign bg_y_pixel_w = py_i[4:0] + bg_tile_y_offset_w;                                   // bg y pixel : set to py input + rom row offset

assign bg_tile_addr_w = {bg_y_pixel_w, bg_x_pixel_w};                                   // concatenate y and x pixel counts for address
///////////////////////////////////
// BACKGROUND TILE ROM
bg_rom MR3 (.clk_i(clk_i), .addr(bg_tile_addr_w), .color_o(bg_tile_color_w));

//////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////
assign abs_x_max_curr_o = abs_x_max_curr_r;
assign abs_x0_curr_o = abs_x0_curr_r;


assign map_region_w = disp_active_i && (py_i > (LEVEL3 - 1)) ? 1 : 0;
assign bg_active_o = bg_region_w;
assign map_disp_active = (map_region_w || bg_region_w);

assign currColDisplay_o = currColDisplay_w;

// enable/disable forward movement 
assign fwd_en     = (endOfMap_w) || (collision_right_i == TRUE) ? 0 : 1;
// enable/disable reverse movement 
assign rvs_en     = ((mapRAM_tail_r == 0) && (scroll_x_count_r == 0)) || 
                     (collision_left_i == TRUE) || (endOfMap_w == TRUE)  ? 0 : 1;
assign endOfMap_w = (mapRAM_head_r == MAP_MAX_ADDR) ? 1 : 0;
assign endOfMap_o = endOfMap_w;
assign color_o    = blackTile_r                        ? BLACK :
                    map_region_w && ~ emptyTile_r      ? map_tile_color :
                    bg_region_w                        ? bg_tile_color_w :
                    0;
endmodule
