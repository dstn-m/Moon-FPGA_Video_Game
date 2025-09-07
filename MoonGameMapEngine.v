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
//              addressed to determine which tile to display based on the map Object read from memory.
//              
//              Map imagery is stored as 16x16 pixel tiles. 
//
//              There are 10 map columns visible when centered and 11 visible
//              when off-center due to scrolling.  
//              A series of counters manages the scrolling, which is also subject to 'enable' 
//              signals based on collision or the bookends formed by the start and end of the map. 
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
    input clk_i, rst_i, char_body,
    input disp_active_i, fwd_i, rvs_i, screenRefresh_i,
    input [10:0] px_i, py_i,
    input collision_right_i, collision_left_i,
    output map_disp_active, 
    output [3:0] surfaceActive_o,
    output [3:0]currColDisplay_o,
	output [(MAPMEM_BITS*(DISPLAY_COLS+1))-1:0] mapDataRAM_o,
    output [11:0] color_o
    );

//////////////////////////////////////////////////////////////////////////////////

// local parameters 
localparam SCROLL_X_INCR= 2;    // number of pixels to increment per frame when scrolling
localparam SURFACE_INACT= 8'b00011000;
localparam INIT_WAIT_ST  = 3'b000,
           DISP_FRAME_ST = 3'b001,
           SCROLL_INCR_ST= 3'b010,
           MEM_INC_ST    = 3'b011,
           LOAD_RAM_ST   = 3'b100,
           EOF_WAIT_ST   = 3'b101;
reg [2:0] frame_st_r = INIT_WAIT_ST, 
          frameNext_st_r;
//////////////////////////////////////////////////////////////////////////////////
// object tile 'addresses' -> set to true when 
// tile of object is active. Each of these 'tiles' represents
// a 16x16 pixel tile
//          
//       OBJECT 64x64 pixels-> 16 16x16 pixel tiles          
//      ---------------------
//      | 0  | 1  | 2  | 3  |   
//      ---------------------
//      | 4  | 5  | 6  | 7  |
//      ---------------------
//      | 8  | 9  | 10 | 11 |
//      ---------------------
//      | 12 | 13 | 14 | 15 |
//      ---------------------

wire [5:0] map_col_x_cnt;
reg[5:0]  //map_col_x_cnt = 0,                    // 0 - 63
          map_col_x_cnt_prev = 0;

wire[10:0] py_offset_w;                         // use py_i to generate row coordinates, offset by LEVEL3 pixels
assign py_offset_w = py_i - LEVEL3;

wire[1:0] objectRow_w, objectCol_w;
assign objectRow_w  = py_offset_w[5:4];         // row 0 - 3
assign objectCol_w  = map_col_x_cnt[5:4];       // col 0 - 3

wire[3:0] objectTile_w;                         // tiles 0 - 15
assign objectTile_w = {objectRow_w, objectCol_w};   // {y, x}

// positional categories of object tiles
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
                          
//reg [3:0]surfaceActive_r = 0;                    // determine if the top of the object surface is active - use for grounding the player                                                       

wire [1:0] activeLevel_w;
assign activeLevel_w = ~py_offset_w[7:6];    // levels 0 - 3, 3 is highest so invert the value

//////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////
//-- state variables --//
localparam gamestate_START  = 3'b000;
localparam gamestate_LOAD   = 3'b001; 
localparam gamestate_LEVEL  = 3'b010;
localparam gamestate_BOSS   = 3'b011;
localparam gamestate_FAIL   = 3'b100;

reg[2:0] gamestate_Curr, gamestate_Next;
//////////////////////////////////////////////////////////////////////////////////
// tile display 
wire[11:0]map_tile_color, bg_tile_color_w; 
reg[11:0] map_tile_color_r,
          map_tile_color_prev_r;

reg screenRefreshPrev_r;
wire endOfFrame_w;

wire gnd_upper, gnd_lower, corner_left, corner_right, edge_left, edge_right, dbl_lvl, wall_tile;

wire endOfDisplayRow_w, map_end, mem_addr_shift_r, mem_addr_shift_l, map_active;
wire fwd_w, fwd_en, rvs_w, rvs_en;   

assign fwd_w = !rvs_i && fwd_i && fwd_en ? 1 : 0;
assign rvs_w = !fwd_i && rvs_i && rvs_en ? 1 : 0;  
     
reg scroll_en = 0, scroll_dir = 1, scroll_dir_prev = 1;    // 1 = fwd, 0 = rvs 
reg wall_collision_fwd = 0, wall_collision_rvs = 0;

reg[MAP_MEM_SIZE-1:0] scroll_cnt = 0;
        
    // 'x' counters
wire[3:0] currColDisplay_r, //= 0,          // columns 0 - 10
         prevColDisplay_r;  
reg [3:0]colDisplayNext_r;        

reg[5:0] scroll_x_count_r = 0,          // count of how many pixels the display has shifted - rolls over after 63 - scroll_x_increment
         scroll_x_count_next_r,
         scroll_x_count_prev_r = 0;

wire map_region_w;

//////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////
//-- ROMS --//

//********* 
localparam  RAM_IDLE    = 4'b0000,
            RAM_READY   = 4'b0001,
            RAM_LOADING = 4'b0010,
            RAM_READ    = 4'b0011,
            RAM_DONE    = 4'b0100;
            
reg[3:0] ramLoadState = RAM_READY, 
         ramLoadNextState = RAM_READY;
reg[3:0] loadingAddrOffset_r = 0, 
         loadingAddrOffsetNext_r;


reg [MAPMEM_BITS-1:0] mapDataRAM_r[0:DISPLAY_COLS];
//wire [MAPMEM_BITS-1:0] mapDataRAM_w[0:DISPLAY_COLS];
wire[MAPMEM_BITS-1:0] map_ROM_data_w;
reg [MAPMEM_BITS-1:0] mapRAM_tail_r = 0, mapRAM_head_r = 10;

//reg[MAP_MEM_SIZE-1:0] mapCurrMemAddr_r = 0, mapPrevMemAddr_r; 
wire[MAP_MEM_SIZE-1:0] mapCurrMemAddr_w;
reg [MAP_MEM_SIZE-1:0] mapCurrMemAddr_r;
assign mapCurrMemAddr_w = mapRAM_tail_r + loadingAddrOffset_r;//colDisplayNext_r;//colDisplayNext_r;//currColDisplay_r;

// pack the output with contents of RAM
assign mapDataRAM_o = {mapDataRAM_r[10],mapDataRAM_r[9],mapDataRAM_r[8],
                       mapDataRAM_r[7], mapDataRAM_r[6],mapDataRAM_r[5],
                       mapDataRAM_r[4], mapDataRAM_r[3],mapDataRAM_r[2],
                       mapDataRAM_r[1], mapDataRAM_r[0]};

// object wires 
wire[OBJECT_BITS-1:0] currentObject_w;

assign currentObject_w = activeLevel_w == 3 ? mapDataRAM_r[currColDisplay_r][31:24] :
                         activeLevel_w == 2 ? mapDataRAM_r[currColDisplay_r][23:16] :   
                         activeLevel_w == 1 ? mapDataRAM_r[currColDisplay_r][15:8] :
                         activeLevel_w == 0 ? mapDataRAM_r[currColDisplay_r][7:0] :
                         EMPTY_O;                    

/*
assign currentObject_w = activeLevel_w == 3 ? map_ROM_data_w[31:24] :
                         activeLevel_w == 2 ? map_ROM_data_w[23:16] :   
                         activeLevel_w == 1 ? map_ROM_data_w[15:8] :
                         activeLevel_w == 0 ? map_ROM_data_w[7:0] :
                         EMPTY_O; 
                         
                         */
//mapDataRAM_r[currColDisplay_r] >> (activeLevel_w << 3);  // get byte for the active level

// MAP ROM 
map_rom  #(.ADDR_SIZE(MAP_MEM_SIZE), .MEM_SIZE(MAPMEM_BITS))
      MR1 (.clk_i(clk_i), .mem_addr_i(mapCurrMemAddr_w), .map_mem_data_o(map_ROM_data_w));

localparam FILL_OFFSET      = 0,
           CORNER_OFFSET    = 16,
           FLAT_OFFSET      = 32,
           CUBE_OFFSET      = 48;  
//////////////////////////////////////////////////////////////////////////////////          
//////////////////////////////////////////////////////////////////////////////////
// display tile addressing
reg[5:0] tile_y_romOffset;        // choose which tile to read
wire[3:0] tile_col_w; 
wire[5:0] tile_row_w;
wire[10:0] tile_addr_w;
reg[10:0] tile_addr_r = 0;
reg emptyTile_r = 0;
///////////////////////////////////
// MAP TILE ROM     
gnd_tile_rom MR2 (.clk_i(clk_i), .addr(tile_addr_w), .color_o(map_tile_color));
///////////////////////////////////
// OBJECT CONSTRUCTOR
// assign display tile and orientation based on map object
//////////////////////////////////////////////////////////////////////////////////
always @(*) begin
    emptyTile_r  = 0;
    tile_addr_r = 0;
    tile_y_romOffset = FILL_OFFSET;
    //surfaceActive_r = 0;
    
    case(currentObject_w)
     
        FLAT_O : begin
            if (TOP_ROW_w) begin
                tile_y_romOffset = FLAT_OFFSET;      
            end
            else begin
                tile_y_romOffset = FILL_OFFSET;
            end  
            tile_addr_r = {(tile_y_romOffset + tile_row_w), tile_col_w};     

                 
        end
        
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
        
        PLATFORM_O : begin
            if (TOP_ROW_w) begin
                tile_y_romOffset = CUBE_OFFSET;    
                tile_addr_r = {(tile_row_w + tile_y_romOffset), tile_col_w};                 
            end
            else begin 
                emptyTile_r = 1;      
            end

        end
        
        FILL_O : begin
            tile_y_romOffset = FILL_OFFSET;  
            tile_addr_r = {(tile_y_romOffset + tile_row_w), tile_col_w};
        
        
        end
        
        EMPTY_O : begin 
            emptyTile_r = 1;

        end    
        
        default :
            emptyTile_r = 1;
         
    endcase

end

                   
assign tile_col_w = map_col_x_cnt[3:0];
assign tile_row_w = py_offset_w[3:0];// + tile_y_romOffset;//tile_y_cnt; 
assign tile_addr_w = tile_addr_r;

// IF OBJECTS IN CURRENT COLUMN ARE ACTIVE SURFACES (WALKABLE) SET BITS TO 1 
// FILL_O IS ALL 1'S, SO CHECK THAT CONDITION FIRST

assign surfaceActive_o[3] = (mapDataRAM_r[currColDisplay_r][31:24] == FILL_O) ? 0 : |((mapDataRAM_r[currColDisplay_r][31:24] & SURFACE_ACT));
assign surfaceActive_o[2] = (mapDataRAM_r[currColDisplay_r][23:16] == FILL_O) ? 0 : |((mapDataRAM_r[currColDisplay_r][23:16] & SURFACE_ACT));
assign surfaceActive_o[1] = (mapDataRAM_r[currColDisplay_r][15:8]  == FILL_O) ? 0 : |((mapDataRAM_r[currColDisplay_r][15:8]  & SURFACE_ACT));
assign surfaceActive_o[0] = (mapDataRAM_r[currColDisplay_r][7:0]   == FILL_O) ? 0 : |((mapDataRAM_r[currColDisplay_r][7:0]   & SURFACE_ACT));

/*
assign surfaceActive_o[3] = (mapDataRAM_r[currColDisplay_r][31:24]  == FLAT_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][31:24]  == LEFT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][31:24]  == RIGHT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][31:24]  == HILL_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][31:24]  == PLATFORM_O) ? 1 : 0;
assign surfaceActive_o[2] = (mapDataRAM_r[currColDisplay_r][23:16]  == FLAT_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][23:16]  == LEFT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][23:16]  == RIGHT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][23:16]  == HILL_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][23:16]  == PLATFORM_O) ? 1 : 0;                           
assign surfaceActive_o[1] = (mapDataRAM_r[currColDisplay_r][15:8]   == FLAT_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][15:8]   == LEFT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][15:8]   == RIGHT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][15:8]   == HILL_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][15:8]   == PLATFORM_O) ? 1 : 0;
assign surfaceActive_o[0] = (mapDataRAM_r[currColDisplay_r][7:0]    == FLAT_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][7:0]    == LEFT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][7:0]    == RIGHT_CORNER_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][7:0]    == HILL_O) ? 1 :
                            (mapDataRAM_r[currColDisplay_r][7:0]    == PLATFORM_O) ? 1 : 0;
*/

//////////////////////////////////////////////////////////////////////////////////
wire [9:0] disp_col_counter_w;
assign disp_col_counter_w = px_i[9:0] + scroll_x_count_r;
assign currColDisplay_r = disp_col_counter_w[9:6];

assign map_col_x_cnt = px_i[5:0] + scroll_x_count_r;//(disp_active_i) ? px_i[5:0] + scroll_x_count_r : //map_region_w
                       //                              scroll_x_count_r;
    // map column counter // 
        // default count is 0-9
reg [1:0] clk_counter_r = 0;


// clk_counter_r counts to 0-3 and rolls over. Since the module runs at 100 MHz and VGA pixel counter runs at 25 MHz,
// this essentially yields a trigger at every posedge of the 25 MHz clock
// column counter is synchronous with the pixel counter - columns should increment when pixel count is 63
/*
always @ (posedge clk_i) begin 
    if(rst_i) begin 
        currColDisplay_r    <= 0;
        clk_counter_r       <= 0;
    end     
    else begin
        
        // VGA px_ counts 0-479 (480 count)... this is divisible by 4,
        // so the clock counter should roll over to 0 when new frame starts 
        clk_counter_r <= clk_counter_r + 1;    
        if (clk_counter_r == 2) begin 
            if (disp_active_i) begin
                if (map_col_x_cnt == COL_WIDTH - 1)
                    currColDisplay_r <= currColDisplay_r + 1;               
                else 
                    currColDisplay_r <= currColDisplay_r;
            end
            else 
                currColDisplay_r <= 0;
        end 
        else 
            currColDisplay_r <= currColDisplay_r;
        
    end     
end 
*/
/*
always @(*) begin 
    colDisplayNext_r = currColDisplay_r;
    if (disp_active_i) begin
        if (map_col_x_cnt == COL_WIDTH - 1)begin
            if(currColDisplay_r == 10)  
                colDisplayNext_r = 0;              
            else 
                colDisplayNext_r = currColDisplay_r + 1;
        end             
    end 
    else 
        colDisplayNext_r = 0;
end  
*/
/*
always @(posedge clk_i) begin 
    if(rst_i) begin
        ramLoadState <= RAM_READY;  
        loadingAddrOffset_r <= 0;    
    end
    else begin 
        ramLoadState <= ramLoadNextState;
        loadingAddrOffset_r <= loadingAddrOffsetNext_r;
        if(ramLoadState == RAM_READ) begin     
            mapDataRAM_r[loadingAddrOffset_r] <= map_ROM_data_w;   // LATCH MAP COL INTO RAM 
        end 
        
    end 
end     

*/



/*
// rom takes 1 clock cycle to register the address and output new data, 
// use one state to increment address and next state to read the data   
always @(*) begin 

    ramLoadNextState        = ramLoadState;
    loadingAddrOffsetNext_r = loadingAddrOffset_r;
    
    case(ramLoadState)
        RAM_IDLE : begin
            loadingAddrOffsetNext_r = 0;
            if(frame_st_r == LOAD_RAM_ST) begin                
                ramLoadNextState = RAM_READY;
            end     
            else 
                ramLoadNextState = RAM_IDLE;
        end 
        
        RAM_READY : begin 
            // buffer state 
            loadingAddrOffsetNext_r = 0;
            ramLoadNextState = RAM_READ;
        end         
        
        RAM_LOADING : begin      
            if(loadingAddrOffset_r == 10) begin 
                //loadingAddrOffsetNext_r = 0;
                ramLoadNextState = RAM_DONE;
            end 
            else begin 
                loadingAddrOffsetNext_r = loadingAddrOffset_r + 1;               
                ramLoadNextState = RAM_READ;            
            end 
        end

        RAM_READ : begin//
            ramLoadNextState = RAM_LOADING;       
            //mapDataRAM_r[loadingAddrOffsetNext_r] = map_ROM_data_w;            
        end 
        
        RAM_DONE : begin 
            loadingAddrOffsetNext_r = 0;
            ramLoadNextState = RAM_IDLE;
        end 
        default : begin 
            loadingAddrOffsetNext_r = 0;
            ramLoadNextState = RAM_IDLE;        
        end   
    endcase
    
end             
*/
// scrolling offset - shifts visible map left or right by offsetting start/end points of visible frame 
// drives the mapRam_tail/head 



always @ (posedge clk_i) begin 
    if(rst_i) begin   
    // load default values 
        frame_st_r              <= INIT_WAIT_ST;
        scroll_x_count_r        <= 0;
        scroll_x_count_prev_r   <= 0;        
        mapRAM_tail_r           <= 0;
        mapRAM_head_r           <= 10;
        screenRefreshPrev_r     <= 0;
    end 
    else begin
        screenRefreshPrev_r <= screenRefresh_i;
        case (frame_st_r) 
            INIT_WAIT_ST : begin 
                frame_st_r      <= DISP_FRAME_ST;   
            end 
            DISP_FRAME_ST : begin 
                if(endOfFrame_w) 
                    frame_st_r  <= SCROLL_INCR_ST; 
                else 
                    frame_st_r  <= DISP_FRAME_ST;                                 
            end 
            SCROLL_INCR_ST : begin 
                if (fwd_w)      
                    scroll_x_count_r <= scroll_x_count_r + SCROLL_X_INCR;    
                else if (rvs_w)          
                    scroll_x_count_r <= scroll_x_count_r - SCROLL_X_INCR;        
                else 
                    scroll_x_count_r <= scroll_x_count_r;
                    
                frame_st_r <= MEM_INC_ST;
            end 
            MEM_INC_ST : begin 
                if ((scroll_x_count_r == (COL_WIDTH - SCROLL_X_INCR)) && rvs_w) begin // was 0
                    mapRAM_tail_r <= mapRAM_tail_r - 1;
                    mapRAM_head_r <= mapRAM_head_r - 1;
                end
                else if ((scroll_x_count_r == (0)) && fwd_w) begin//(COL_WIDTH - SCROLL_X_INCR)) && fwd_w) begin // next scroll_x_count will be 0
                    mapRAM_tail_r <= mapRAM_tail_r + 1;
                    mapRAM_head_r <= mapRAM_head_r + 1;
                end
                else begin
                    mapRAM_tail_r <= mapRAM_tail_r;    
                    mapRAM_head_r <= mapRAM_head_r;    
                end
                
                frame_st_r <= LOAD_RAM_ST;
            end 
            LOAD_RAM_ST : begin 
                // trigger the ramLoadState block to begin refreshing the RAM 
                frame_st_r <= EOF_WAIT_ST;
            end 
            EOF_WAIT_ST : begin 
                if(px_i == MAX_X_CNT && py_i == MAX_Y_CNT) 
                    frame_st_r <= DISP_FRAME_ST;
                else 
                    frame_st_r <= EOF_WAIT_ST;
            end 
            default : begin 
                frame_st_r <= INIT_WAIT_ST;
            end             
        endcase 
    end 
end     

assign endOfFrame_w = (screenRefresh_i & ~screenRefreshPrev_r) ? TRUE : FALSE;  // one-shot pulse driven by screenRefresh signal   

always @(posedge clk_i) begin 
    if(rst_i) begin
        ramLoadState                             <= RAM_READY;  
        loadingAddrOffset_r                      <= 0;    
    end
    else begin 
        case(ramLoadState)
            RAM_IDLE : begin
                if(frame_st_r == LOAD_RAM_ST)                
                    ramLoadState                 <= RAM_READY;                   
                else 
                    ramLoadState                 <= RAM_IDLE;
                loadingAddrOffset_r              <= 0;                    
            end 
            
            RAM_READY : begin 
                // buffer state 
                loadingAddrOffset_r              <= loadingAddrOffset_r;
                ramLoadState                     <= RAM_READ;
            end         
            
            RAM_LOADING : begin      
                if(loadingAddrOffset_r == 10) begin 
                    loadingAddrOffsetNext_r      <= 0;
                    ramLoadState                 <= RAM_DONE;
                end 
                else begin 
                    loadingAddrOffset_r          <= loadingAddrOffset_r + 1;               
                    ramLoadState                 <= RAM_READY;            
                end 
            end
    
            RAM_READ : begin//
                loadingAddrOffset_r               <= loadingAddrOffset_r;
                ramLoadState                      <= RAM_LOADING;       
                mapDataRAM_r[loadingAddrOffset_r] <= map_ROM_data_w;            
            end 
            
            RAM_DONE : begin 
                loadingAddrOffset_r               <= 0;
                ramLoadState                      <= RAM_IDLE;
            end 
            default : begin 
                loadingAddrOffset_r               <= 0;
                ramLoadState                      <= RAM_IDLE;        
            end   
        endcase

    end
end


/*   
always @ (posedge clk_i) begin 
    if(rst_i) begin
        // load default values 
        scroll_x_count_r <= 0;
        scroll_x_count_prev_r <= 0;
    end
    else begin
        screenRefreshPrev_r <= screenRefresh_i;
        
        
        scroll_x_count_prev_r <= scroll_x_count_r;
        if (endOfFrame_w) begin    
            if (fwd_w) begin     
                scroll_x_count_r <= scroll_x_count_r + SCROLL_X_INCR;    
            end
            else if (rvs_w) begin         
                scroll_x_count_r <= scroll_x_count_r - SCROLL_X_INCR;       
            end 
        end 
    end   
end 



always @(posedge clk_i) begin
    if(rst_i) begin
        // load default values 
        mapRAM_tail_r <= 0;
        mapRAM_head_r <= 10;
    end
    else begin
    
        if(endOfFrame_w) begin
            if ((scroll_x_count_r == 0) && rvs_w) begin 
                mapRAM_tail_r <= mapRAM_tail_r - 1;
                mapRAM_head_r <= mapRAM_head_r - 1;
            end
            else if ((scroll_x_count_r == (COL_WIDTH - SCROLL_X_INCR)) && fwd_w) begin // next scroll_x_count will be 0
                mapRAM_tail_r <= mapRAM_tail_r + 1;
                mapRAM_head_r <= mapRAM_head_r + 1;
            end
            else begin
                ;
            end  
        end
        
        //mapCurrMemAddr_r <= mapRAM_tail_r + colDisplayNext_r;//currColDisplay_r;
    end             
end
*/  

//////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////
// BACKGROUND DISPLAY
wire bg_region_w;
wire[5:0] bg_tile_y_offset_w;   // 0 - 63
wire[4:0] bg_x_pixel_w;         // 0 - 31 
wire[5:0] bg_y_pixel_w;         // 0 - 63
wire[11:0] bg_tile_addr_w;      // 0 - max tile addr

reg[4:0] bg_x_count_r = 0;

///////////////////////////////////
// increment x pixels while in visible region
// when end of screen reached, shift by upper bits of scroll_x_count
// this moves the background at a slower rate than the foreground
///////////////////////////////////
//always @ (posedge clk_i) begin 
//    if(rst_i) begin
//        bg_x_count_r <= 0;
//    end
//    else begin

//        bg_x_count_r <= (bg_region_w) ? bg_x_count_r + 1 : 
//                                        scroll_x_count_r[5:1];
//    end
//end

///////////////////////////////////
assign bg_region_w = (py_i > (BG_START_Y - 1)) && disp_active_i ? 1 : 0;                // set high when below BG_START and in visible region
assign bg_x_pixel_w = (bg_region_w) ? px_i[4:0] + scroll_x_count_r[5:1] : //map_region_w
                      scroll_x_count_r[5:1];

//bg_x_count_r;                                                     // bg x-pixel : set to registered x count

assign bg_tile_y_offset_w = bg_region_w && (py_i < (BG_START_Y + BG_TILE_XY)) ? 32 : 0; // offset rom row for first 32 pixels of bg region

assign bg_y_pixel_w = py_i[4:0] + bg_tile_y_offset_w;                                   // bg y pixel : set to py input + rom row offset

assign bg_tile_addr_w = {bg_y_pixel_w, bg_x_pixel_w};                                   // concatenate y and x pixel counts for address
///////////////////////////////////
// BACKGROUND TILE ROM
// rom output is asynchronous, updates immediately when input address is changed
bg_rom MR3 (.clk_i(clk_i), .addr(bg_tile_addr_w), .color_o(bg_tile_color_w));

//////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////

assign map_region_w = disp_active_i && (py_i > (LEVEL3 - 1)) ? 1 : 0;
assign map_disp_active = (map_region_w || bg_region_w);

assign currColDisplay_o = currColDisplay_r;//currColDisplay_r;

assign fwd_en = (mapRAM_head_r == MAP_MAX_ADDR) || (collision_right_i == TRUE) ? 0 : 1;
assign rvs_en = ((mapRAM_tail_r == 0) && (scroll_x_count_r == 0)) || 
                (collision_left_i == TRUE)  ? 0 : 1;

assign color_o = map_region_w && ~ emptyTile_r      ? map_tile_color :
                 bg_region_w                        ? bg_tile_color_w :
                 0;
endmodule
