set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

set_property PACKAGE_PIN W5 [get_ports clk_i]
set_property IOSTANDARD LVCMOS33 [get_ports clk_i]
create_clock -period 10.000 -name clk_i [get_ports clk_i]

set_property PACKAGE_PIN U17 [get_ports rst_i]
set_property IOSTANDARD LVCMOS33 [get_ports rst_i]
set_property PACKAGE_PIN T17 [get_ports BTNR_i]
set_property IOSTANDARD LVCMOS33 [get_ports BTNR_i]
set_property PACKAGE_PIN W19 [get_ports BTNL_i]
set_property IOSTANDARD LVCMOS33 [get_ports BTNL_i]
set_property PACKAGE_PIN T18 [get_ports BTNU_i]
set_property IOSTANDARD LVCMOS33 [get_ports BTNU_i]
set_property PACKAGE_PIN U18 [get_ports BTNC_i]
set_property IOSTANDARD LVCMOS33 [get_ports BTNC_i]
##VGA
set_property PACKAGE_PIN G19 [get_ports {red_o[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {red_o[0]}]
set_property PACKAGE_PIN H19 [get_ports {red_o[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {red_o[1]}]
set_property PACKAGE_PIN J19 [get_ports {red_o[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {red_o[2]}]
set_property PACKAGE_PIN N19 [get_ports {red_o[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {red_o[3]}]
set_property PACKAGE_PIN N18 [get_ports {blu_o[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {blu_o[0]}]
set_property PACKAGE_PIN L18 [get_ports {blu_o[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {blu_o[1]}]
set_property PACKAGE_PIN K18 [get_ports {blu_o[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {blu_o[2]}]
set_property PACKAGE_PIN J18 [get_ports {blu_o[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {blu_o[3]}]
set_property PACKAGE_PIN J17 [get_ports {grn_o[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {grn_o[0]}]
set_property PACKAGE_PIN H17 [get_ports {grn_o[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {grn_o[1]}]
set_property PACKAGE_PIN G17 [get_ports {grn_o[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {grn_o[2]}]
set_property PACKAGE_PIN D17 [get_ports {grn_o[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {grn_o[3]}]
set_property PACKAGE_PIN P19 [get_ports hsync_o]
set_property IOSTANDARD LVCMOS33 [get_ports hsync_o]
set_property PACKAGE_PIN R19 [get_ports vsync_o]
set_property IOSTANDARD LVCMOS33 [get_ports vsync_o]

# AUDIO
##Sch name = JA1
set_property PACKAGE_PIN J1 [get_ports scrn_right_n_i]
set_property IOSTANDARD LVCMOS33 [get_ports scrn_right_n_i]
##Sch name = JA2
set_property PACKAGE_PIN L2 [get_ports jump_n_i]
set_property IOSTANDARD LVCMOS33 [get_ports jump_n_i]
##Sch name = JA3
set_property PACKAGE_PIN J2 [get_ports scrn_left_n_i]
set_property IOSTANDARD LVCMOS33 [get_ports scrn_left_n_i]
##Sch name = JA4
set_property PACKAGE_PIN G2 [get_ports fire_btn_n_i]
set_property IOSTANDARD LVCMOS33 [get_ports fire_btn_n_i]
##Sch name = JA7
set_property PACKAGE_PIN H1 [get_ports audioPWM_o]
set_property IOSTANDARD LVCMOS33 [get_ports audioPWM_o]


##Pmod Header JA
##Sch name = JA1
#set_property PACKAGE_PIN J1 [get_ports {JA[0]}]
#set_property IOSTANDARD LVCMOS33 [get_ports {}]
##Sch name = JA2
#set_property PACKAGE_PIN L2 [get_ports {JA[1]}]
#set_property IOSTANDARD LVCMOS33 [get_ports {}]
##Sch name = JA3
#set_property PACKAGE_PIN J2 [get_ports {JA[2]}]
#set_property IOSTANDARD LVCMOS33 [get_ports {}]
##Sch name = JA4
#set_property PACKAGE_PIN G2 [get_ports {JA[3]}]
#set_property IOSTANDARD LVCMOS33 [get_ports {}]
##Sch name = JA7
#set_property PACKAGE_PIN H1 [get_ports {JA[4]}]
#set_property IOSTANDARD LVCMOS33 [get_ports {}]
##Sch name = JA8
#set_property PACKAGE_PIN K2 [get_ports {JA[5]}]
#set_property IOSTANDARD LVCMOS33 [get_ports {}]
##Sch name = JA9
#set_property PACKAGE_PIN H2 [get_ports {JA[6]}]
#set_property IOSTANDARD LVCMOS33 [get_ports {}]
##Sch name = JA10
#set_property PACKAGE_PIN G3 [get_ports {JA[7]}]
#set_property IOSTANDARD LVCMOS33 [get_ports {}]

##UART BIT-BANG WITH GPIO PINS
##Pmod Header JB
##Sch name = JB1
set_property PACKAGE_PIN A14 [get_ports {uart_rx_i}]					
set_property IOSTANDARD LVCMOS33 [get_ports {uart_rx_i}]

## LEDs
set_property PACKAGE_PIN U16 [get_ports {led_o[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_o[0]}]
set_property PACKAGE_PIN E19 [get_ports {led_o[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_o[1]}]
set_property PACKAGE_PIN U19 [get_ports {led_o[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_o[2]}]
set_property PACKAGE_PIN V19 [get_ports {led_o[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_o[3]}]
set_property PACKAGE_PIN W18 [get_ports {led_o[4]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_o[4]}]
set_property PACKAGE_PIN U15 [get_ports {led_o[5]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_o[5]}]
set_property PACKAGE_PIN U14 [get_ports {led_o[6]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_o[6]}]
set_property PACKAGE_PIN V14 [get_ports {led_o[7]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led_o[7]}]  


set_property BITSTREAM.GENERAL.COMPRESS TRUE [current_design]
set_property BITSTREAM.CONFIG.CONFIGRATE 33 [current_design]
set_property CONFIG_MODE SPIx4 [current_design]
