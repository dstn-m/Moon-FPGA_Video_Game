`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/02/2025 02:48:51 PM
// Design Name: 
// Module Name: MoonGameAscii_rom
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


module MoonGameAscii_rom(
    input clk_i,
    input [7:0] addr,
    output reg [7:0] pixel_o
    );
    
(* rom_style = "block" *)
    
reg[7:0] addr_in;

always @ (posedge clk_i) begin
    addr_in <= addr;            // latch in current address
end 

// standard ascii 5x7 font
// originally from glcdfont.c from Adafruit project

always @*
    case(addr_in)
        8'd0:    pixel_o = 8'h7C; 
        8'd1:    pixel_o = 8'h12; 
        8'd2:    pixel_o = 8'h11; 
        8'd3:    pixel_o = 8'h12; 
        8'd4:    pixel_o = 8'h7C; // A
        8'd5:    pixel_o = 8'h7F; 
        8'd6:    pixel_o = 8'h49; 
        8'd7:    pixel_o = 8'h49; 
        8'd8:    pixel_o = 8'h49; 
        8'd9:    pixel_o = 8'h36; // B
        8'd10:   pixel_o = 8'h3E; 
        8'd11:   pixel_o = 8'h41; 
        8'd12:   pixel_o = 8'h41; 
        8'd13:   pixel_o = 8'h41; 
        8'd14:   pixel_o = 8'h22; // C
        8'd15:   pixel_o = 8'h7F; 
        8'd16:   pixel_o = 8'h41; 
        8'd17:   pixel_o = 8'h41; 
        8'd18:   pixel_o = 8'h41; 
        8'd19:   pixel_o = 8'h3E; // D
        8'd20:   pixel_o = 8'h7F; 
        8'd21:   pixel_o = 8'h49; 
        8'd22:   pixel_o = 8'h49; 
        8'd23:   pixel_o = 8'h49; 
        8'd24:   pixel_o = 8'h41; // E
        8'd25:   pixel_o = 8'h7F; 
        8'd26:   pixel_o = 8'h09; 
        8'd27:   pixel_o = 8'h09; 
        8'd28:   pixel_o = 8'h09; 
        8'd29:   pixel_o = 8'h01; // F
        8'd30:   pixel_o = 8'h3E; 
        8'd31:   pixel_o = 8'h41; 
        8'd32:   pixel_o = 8'h41; 
        8'd33:   pixel_o = 8'h51; 
        8'd34:   pixel_o = 8'h73; // G
        8'd35:   pixel_o = 8'h7F; 
        8'd36:   pixel_o = 8'h08; 
        8'd37:   pixel_o = 8'h08; 
        8'd38:   pixel_o = 8'h08; 
        8'd39:   pixel_o = 8'h7F; // H
        8'd40:   pixel_o = 8'h00; 
        8'd41:   pixel_o = 8'h41; 
        8'd42:   pixel_o = 8'h7F; 
        8'd43:   pixel_o = 8'h41; 
        8'd44:   pixel_o = 8'h00; // I
        8'd45:   pixel_o = 8'h20; 
        8'd46:   pixel_o = 8'h40; 
        8'd47:   pixel_o = 8'h41; 
        8'd48:   pixel_o = 8'h3F; 
        8'd49:   pixel_o = 8'h01; // J
        8'd50:   pixel_o = 8'h7F; 
        8'd51:   pixel_o = 8'h08; 
        8'd52:   pixel_o = 8'h14; 
        8'd53:   pixel_o = 8'h22; 
        8'd54:   pixel_o = 8'h41; // K
        8'd55:   pixel_o = 8'h7F; 
        8'd56:   pixel_o = 8'h40; 
        8'd57:   pixel_o = 8'h40; 
        8'd58:   pixel_o = 8'h40; 
        8'd59:   pixel_o = 8'h40; // L
        8'd60:   pixel_o = 8'h7F; 
        8'd61:   pixel_o = 8'h02; 
        8'd62:   pixel_o = 8'h1C; 
        8'd63:   pixel_o = 8'h02; 
        8'd64:   pixel_o = 8'h7F; // M
        8'd65:   pixel_o = 8'h7F; 
        8'd66:   pixel_o = 8'h04; 
        8'd67:   pixel_o = 8'h08; 
        8'd68:   pixel_o = 8'h10; 
        8'd69:   pixel_o = 8'h7F; // N
        8'd70:   pixel_o = 8'h3E; 
        8'd71:   pixel_o = 8'h41; 
        8'd72:   pixel_o = 8'h41; 
        8'd73:   pixel_o = 8'h41; 
        8'd74:   pixel_o = 8'h3E; // O
        8'd75:   pixel_o = 8'h7F; 
        8'd76:   pixel_o = 8'h09; 
        8'd77:   pixel_o = 8'h09; 
        8'd78:   pixel_o = 8'h09; 
        8'd79:   pixel_o = 8'h06; // P
        8'd80:   pixel_o = 8'h3E; 
        8'd81:   pixel_o = 8'h41; 
        8'd82:   pixel_o = 8'h51; 
        8'd83:   pixel_o = 8'h21; 
        8'd84:   pixel_o = 8'h5E; // Q
        8'd85:   pixel_o = 8'h7F; 
        8'd86:   pixel_o = 8'h09; 
        8'd87:   pixel_o = 8'h19; 
        8'd88:   pixel_o = 8'h29; 
        8'd89:   pixel_o = 8'h46; // R
        8'd90:   pixel_o = 8'h26; 
        8'd91:   pixel_o = 8'h49; 
        8'd92:   pixel_o = 8'h49; 
        8'd93:   pixel_o = 8'h49; 
        8'd94:   pixel_o = 8'h32; // S
        8'd95:   pixel_o = 8'h03; 
        8'd96:   pixel_o = 8'h01; 
        8'd97:   pixel_o = 8'h7F; 
        8'd98:   pixel_o = 8'h01; 
        8'd99:   pixel_o = 8'h03; // T
        8'd100:  pixel_o = 8'h3F; 
        8'd101:  pixel_o = 8'h40; 
        8'd102:  pixel_o = 8'h40; 
        8'd103:  pixel_o = 8'h40; 
        8'd104:  pixel_o = 8'h3F; // U
        8'd105:  pixel_o = 8'h1F; 
        8'd106:  pixel_o = 8'h20; 
        8'd107:  pixel_o = 8'h40; 
        8'd108:  pixel_o = 8'h20; 
        8'd109:  pixel_o = 8'h1F; // V
        8'd110:  pixel_o = 8'h3F; 
        8'd111:  pixel_o = 8'h40; 
        8'd112:  pixel_o = 8'h38; 
        8'd113:  pixel_o = 8'h40; 
        8'd114:  pixel_o = 8'h3F; // W
        8'd115:  pixel_o = 8'h63; 
        8'd116:  pixel_o = 8'h14; 
        8'd117:  pixel_o = 8'h08; 
        8'd118:  pixel_o = 8'h14; 
        8'd119:  pixel_o = 8'h63; // X
        8'd120:  pixel_o = 8'h03; 
        8'd121:  pixel_o = 8'h04; 
        8'd122:  pixel_o = 8'h78; 
        8'd123:  pixel_o = 8'h04; 
        8'd124:  pixel_o = 8'h03; // Y
        8'd125:  pixel_o = 8'h61; 
        8'd126:  pixel_o = 8'h59; 
        8'd127:  pixel_o = 8'h49; 
        8'd128:  pixel_o = 8'h4D; 
        8'd129:  pixel_o = 8'h43; // Z
        8'd130:  pixel_o = 8'h3E;
        8'd131:  pixel_o = 8'h51; 
        8'd132:  pixel_o = 8'h49; 
        8'd133:  pixel_o = 8'h45; 
        8'd134:  pixel_o = 8'h3E; // 0
        8'd135:  pixel_o = 8'h00; 
        8'd136:  pixel_o = 8'h42; 
        8'd137:  pixel_o = 8'h7F; 
        8'd138:  pixel_o = 8'h40; 
        8'd139:  pixel_o = 8'h00; // 1
        8'd140:  pixel_o = 8'h72; 
        8'd141:  pixel_o = 8'h49; 
        8'd142:  pixel_o = 8'h49; 
        8'd143:  pixel_o = 8'h49; 
        8'd144:  pixel_o = 8'h46; // 2
        8'd145:  pixel_o = 8'h21; 
        8'd146:  pixel_o = 8'h41; 
        8'd147:  pixel_o = 8'h49; 
        8'd148:  pixel_o = 8'h4D; 
        8'd149:  pixel_o = 8'h33; // 3
        8'd150:  pixel_o = 8'h18; 
        8'd151:  pixel_o = 8'h14; 
        8'd152:  pixel_o = 8'h12; 
        8'd153:  pixel_o = 8'h7F; 
        8'd154:  pixel_o = 8'h10; // 4
        8'd155:  pixel_o = 8'h27; 
        8'd156:  pixel_o = 8'h45; 
        8'd157:  pixel_o = 8'h45; 
        8'd158:  pixel_o = 8'h45; 
        8'd159:  pixel_o = 8'h39; // 5
        8'd160:  pixel_o = 8'h3C; 
        8'd161:  pixel_o = 8'h4A; 
        8'd162:  pixel_o = 8'h49; 
        8'd163:  pixel_o = 8'h49; 
        8'd164:  pixel_o = 8'h31; // 6
        8'd165:  pixel_o = 8'h41; 
        8'd166:  pixel_o = 8'h21; 
        8'd167:  pixel_o = 8'h11; 
        8'd168:  pixel_o = 8'h09; 
        8'd169:  pixel_o = 8'h07; // 7
        8'd170:  pixel_o = 8'h36; 
        8'd171:  pixel_o = 8'h49; 
        8'd172:  pixel_o = 8'h49; 
        8'd173:  pixel_o = 8'h49; 
        8'd174:  pixel_o = 8'h36; // 8
        8'd175:  pixel_o = 8'h46; 
        8'd176:  pixel_o = 8'h49; 
        8'd177:  pixel_o = 8'h49; 
        8'd178:  pixel_o = 8'h29; 
        8'd179:  pixel_o = 8'h1E; // 9
        8'd180:  pixel_o = 8'h00; 
        8'd181:  pixel_o = 8'h00; 
        8'd182:  pixel_o = 8'h00; 
        8'd183:  pixel_o = 8'h00; 
        8'd184:  pixel_o = 8'h00; // Space             
        default: pixel_o = 8'h00;    
    endcase     
endmodule
