# HBE-Combo II-DLD / Spartan-7 xc7s75fgga484-1

# 50 MHz board clock
set_property PACKAGE_PIN B6 [get_ports clk_50mhz]
set_property IOSTANDARD LVCMOS33 [get_ports clk_50mhz]
create_clock -name sys_clk -period 20.000 [get_ports clk_50mhz]

# Verified pushbuttons: SW1 reset, SW2 clear/re-arm
set_property PACKAGE_PIN K4 [get_ports rst_p]
set_property PACKAGE_PIN N8 [get_ports clear_button]
set_property IOSTANDARD LVCMOS33 [get_ports {rst_p clear_button}]

# Verified DIP switch bank.  The 8-bit value is multiplied by 16 to obtain
# the 12-bit optical threshold.  A value of zero selects the RTL default.
set_property PACKAGE_PIN U4 [get_ports {threshold_switch[0]}]
set_property PACKAGE_PIN V4 [get_ports {threshold_switch[1]}]
set_property PACKAGE_PIN W1 [get_ports {threshold_switch[2]}]
set_property PACKAGE_PIN W4 [get_ports {threshold_switch[3]}]
set_property PACKAGE_PIN T1 [get_ports {threshold_switch[4]}]
set_property PACKAGE_PIN U2 [get_ports {threshold_switch[5]}]
set_property PACKAGE_PIN W3 [get_ports {threshold_switch[6]}]
set_property PACKAGE_PIN Y1 [get_ports {threshold_switch[7]}]
set_property IOSTANDARD LVCMOS33 [get_ports {threshold_switch[*]}]

# STM32 -> FPGA SPI Mode 0, copied from the board-proven LAB7 PORT-A wiring.
# PORT A pin 1 / BDIO_00: SCK
# PORT A pin 2 / BDIO_01: MOSI
# PORT A pin 3 / BDIO_02: CS_N
set_property PACKAGE_PIN F8 [get_ports spi_sck]
set_property PACKAGE_PIN E8 [get_ports spi_mosi]
set_property PACKAGE_PIN A7 [get_ports spi_cs_n]
set_property IOSTANDARD LVCMOS33 [get_ports {spi_sck spi_mosi spi_cs_n}]
set_property PULLUP true [get_ports spi_cs_n]

# On-board LEDs. LED7=endpoint, LED6=baseline, LED5..0=filtered level.
set_property PACKAGE_PIN N5 [get_ports {led[0]}]
set_property PACKAGE_PIN M1 [get_ports {led[1]}]
set_property PACKAGE_PIN M3 [get_ports {led[2]}]
set_property PACKAGE_PIN M7 [get_ports {led[3]}]
set_property PACKAGE_PIN N7 [get_ports {led[4]}]
set_property PACKAGE_PIN M2 [get_ports {led[5]}]
set_property PACKAGE_PIN M4 [get_ports {led[6]}]
set_property PACKAGE_PIN L4 [get_ports {led[7]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[*]}]

# PORT A pin 4 / BDIO_03: oscilloscope endpoint marker.
set_property PACKAGE_PIN G8 [get_ports endpoint_out]
set_property IOSTANDARD LVCMOS33 [get_ports endpoint_out]

# SPI and pushbuttons are asynchronous to the 50 MHz system clock and are
# synchronized inside the RTL.
set_false_path -from [get_ports {spi_sck spi_cs_n spi_mosi rst_p clear_button}]

# Same board mapping as previous RGB button project: SW3=N4, SW4=N1.
set_property PACKAGE_PIN N4 [get_ports average_button]
set_property PACKAGE_PIN N1 [get_ports robust_button]
set_property IOSTANDARD LVCMOS33 [get_ports {average_button robust_button}]
set_false_path -from [get_ports {average_button robust_button}]
