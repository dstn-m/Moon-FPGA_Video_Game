% This script is designed to interpret a basic coded map from an excel document
% and export the necessary binary representations for a Verilog ROM module
% It also reports the number of addresses and the number of bytes needed to represent them
% the map data can be pasted into a verilog bram file and the necessary parameters updated - 
% this tool does not automatically generate the entire bram module, only the data needed for one 

% utilize underscores for readability

% map codes
% -  a 'B' appended on the end indicates a robot should be spawned here
% -  only valid on objects where standing is possible, i.e. flats, corners, platforms

pkg load io

%%%%%%%%%%%%%%%%%%%%%%%%%
% MAP MEMORY OBJECT CODES
%%%%%%%%%%%%%%%%%%%%%%%%%
% FLAT
F     = "10000000";
FB    = "10000001";
% CORNER LEFT
CL    = "01000000";
CLB   = "01000001";
% CORNER RIGHT
CR    = "00100000";
CRB   = "00100001";
% EDGE LEFT
EL    = "00010000";
% EDGE RIGHT
ER    = "00001000";
% HILL
H     = "00000100";
% PLATFORM
P     = "00000010";
PB    = "00000011";
% FILL
FL    = "11111100";
% EMPTY
EMPTY = "00000000";
% DOOR
DR    = "10101010";
% CUBE
CB    = "11000000";
CBB   = "11000001";
% COLUMN
CO    = "00011000";
%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%


% READ THE FILE
[~,mapDataRead,addr,lim] =  xlsread('mapDataLEVEL2.xlsx');
romFile = 'map_rom_LEVEL2.txt';
% get data for creating the rom
maxAddr = length(mapDataRead);

  % num of address bits required
addrBits = length(dec2bin(maxAddr));

for m = 1:maxAddr
  % read bytes for each row to build the data for the column
  for r = 1:4
    % LEVEL 3 -> r = 1
    switch (mapDataRead{r,m})
        % FLAT
      case 'F'
        mByte(r,:) = F;
      case 'FB'
        mByte(r,:) = FB;
        % CORNER LEFT
      case 'CL'
        mByte(r,:) = CL;
      case 'CLB'
        mByte(r,:) = CLB;
        % CORNER RIGHT
      case 'CR'
        mByte(r,:) = CR;
      case'CRB'
        mByte(r,:) = CRB;
        % EDGE LEFT
      case 'EL'
        mByte(r,:) = EL;
        % EDGE RIGHT
      case 'ER'
        mByte(r,:) = ER;
        % HILL
      case 'H'
        mByte(r,:) = H;
        % PLATFORM
      case 'P'
        mByte(r,:) = P;
      case 'PB'
        mByte(r,:) = PB;
        % FILL 
      case 'FL'
        mByte(r,:) = FL;
        %  DOOR 
      case 'DR'
        mByte(r,:) = DR;
        % CUBE 
      case 'CB'
        mByte(r,:) = CB;
      case 'CBB'
        mByte(r,:) = CBB;
        % COLUMN 
      case 'CO'
        mByte(r,:) = CO;
        % EMPTY 
      otherwise
        mByte(r,:) = EMPTY;
    endswitch
  endfor

  % concatenate bytes

  mWord(m,:) = [mByte(1,:), '_', mByte(2,:), '_', mByte(3,:), '_', mByte(4,:)];
endfor

%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%
% CREATE NEW ROM FILE
%%%%%%%%%%%%%%%%%%%%%%%%%
%%%%%%%%%%%%%%%%%%%%%%%%%

fprintf('addr bits = %d\n', addrBits);
fprintf('max addr = %d\n', maxAddr);

s = fopen(romFile, 'wb'); %opens the output file

% WRITE DATA TO FILE
fprintf(s,'Address bits: %d\n',addrBits);
fprintf(s,'Max Address: %d\n',maxAddr-1);
fprintf(s,'RomData\n-------\n');

for i = 1:maxAddr
  fprintf(s,'\t\t%d''d%d: map_mem_data_o \t\t= 32''b%s;',addrBits, i-1, mWord(i, :));
  fprintf(s,'\n');
endfor

fprintf(s,'\t\tdefault: map_mem_data_o \t= 32''b00000000_00000000_00000000_00000000;\n');

fclose(s);
%%%%%%%%%%%%%%%%%%%%%%%%%

