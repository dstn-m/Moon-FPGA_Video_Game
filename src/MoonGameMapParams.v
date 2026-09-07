//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/15/2025 06:40:38 AM
// Design Name: 
// Module Name: MoonGameMapParams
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

parameter MAP_MAX_COLS     = 512,    // max possible address 
parameter MAP_MAX_ADDR     = 127,    // max address populated
parameter MAP_MEM_SIZE     = 8,

parameter COL_WIDTH    = 64,   // width of major columns 

parameter TILE_XY      = 16,   // xy size of small tiles 


parameter MAP_X_ABS_MAX     = COL_WIDTH * MAP_MAX_COLS,
parameter MAP_X_ABS_BITS    = 16,

//////////////////////////////////////////////////////////////////////////////////
// MAP CONSISTS OF 4 LEVELS, EACH 64 PIXELS HIGH
    // ASSIGN PIXEL HEIGHTS
    
parameter LEVEL_HEIGHT = 64,      
parameter LEVEL3       = 223,
parameter LEVEL2       = LEVEL3 + LEVEL_HEIGHT,
parameter LEVEL1       = LEVEL2 + LEVEL_HEIGHT,
parameter LEVEL0       = LEVEL1 + LEVEL_HEIGHT,

parameter L3_MEM       = 31,
parameter L2_MEM       = 23,
parameter L1_MEM       = 15,
parameter L0_MEM       = 7,

parameter LFT_MEM      = 3,
parameter LFT_DN_MEM   = 2,
parameter RT_MEM       = 1,
parameter RT_DN_MEM    = 0,

parameter LMEM         = 1, // left memory
parameter LDMEM        = 0, // left down memory
parameter RMEM         = 1, // right memory 
parameter RDMEM        = 0, // right down memory 

parameter L3_SURF      = 4'b1000,
parameter L2_SURF      = 4'b0100,
parameter L1_SURF      = 4'b0010,
parameter L0_SURF      = 4'b0001,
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

// MAP OBJECTS 
parameter FLAT_O           = 8'b10000000,
parameter LEFT_CORNER_O    = 8'b01000000,
parameter RIGHT_CORNER_O   = 8'b00100000,
parameter LEFT_EDGE_O      = 8'b00010000,
parameter RIGHT_EDGE_O     = 8'b00001000,
parameter HILL_O           = 8'b00000100,
parameter PLATFORM_O       = 8'b00000010,
parameter FILL_O           = 8'b11111100,
parameter EMPTY_O          = 8'b00000000,
parameter VOID_O           = 8'b10101010,
parameter CUBE_O           = 8'b11000000,
parameter COL_O            = 8'b00011000,

parameter [7:0]SURFACE_ACT = FLAT_O | LEFT_CORNER_O | RIGHT_CORNER_O | HILL_O | PLATFORM_O | CUBE_O,

parameter MAPMEM_BITS      = 32,
parameter OBJECT_BITS      = 8,
parameter DISPLAY_COLS     = 10,   // max number of 64 pixel wide columns on screen

//////////////////////////////////////////////////////////////////////////////////
//////////////////////////////////////////////////////////////////////////////////
parameter BG_TILE_XY   = 32,   // xy size of background tiles
parameter BG_X_INC     = 1,
parameter BG_START_Y   = 3*LEVEL_HEIGHT - BG_TILE_XY,

parameter SCROLL_X_INCR= 2    // number of pixels to increment per frame when scrolling


