# MOON – an FPGA side-scroller video game
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/blood_moon.png "blood_moon")  
## Table of Contents
* [Introduction](https://github.com/dstn-m/Moon_Game/blob/main/README.md#Introduction)  
* [Overview and Gameplay](https://github.com/dstn-m/Moon_Game/blob/main/README.md#OverviewandGameplay)    
   * [Player](https://github.com/dstn-m/Moon_Game/blob/main/README.md#Player)    
   * [Moonbots](https://github.com/dstn-m/Moon_Game/blob/main/README.md#Moonbots)  
   * [Controls](https://github.com/dstn-m/Moon_Game/blob/main/README.md#Controls)  
* [Hardware](https://github.com/dstn-m/Moon_Game/blob/main/README.md#Hardware)      
   * [FPGA](https://github.com/dstn-m/Moon_Game/blob/main/README.md#FPGA)     
   * [Control Configurations](https://github.com/dstn-m/Moon_Game/blob/main/README.md#ControlConfigurations)   
   * [Monitor](https://github.com/dstn-m/Moon_Game/blob/main/README.md#Monitor)    
   * [Audio](https://github.com/dstn-m/Moon_Game/blob/main/README.md#Audio)  
   * [My Final Hardware Configuration](https://github.com/dstn-m/Moon_Game/blob/main/README.md#MyFinalHardwareConfiguration)  
* [Play the Game](https://github.com/dstn-m/Moon_Game/blob/main/README.md#PlaytheGame)  
* [References](https://github.com/dstn-m/Moon_Game/blob/main/README.md#References)

---
# Introduction
In this project, I developed an original old-school sidescroller-style video game in Verilog called MOON, complete with sprites and map tiles drawn in MS Paint. I was initially inspired to begin this project by an experience in one of my elective courses, in which a partner and I recreated a simple Wario-ware video game in VHDL. While doing some background research for that project, I came across [Yoshi's Nightmare](https://github.com/jconenna/Yoshis-Nightmare) and [FlaPGA Mario](https://github.com/howardlau1999/flapga-mario), which gave me a lot of good ideas. I wanted to do something a bit more complex and also refamiliarize myself with Verilog, which I’d used in a previous class and a little bit during my co-op. I started developing MOON in 2023 and have worked at it in irregular intervals in my spare time between other projects. It’s evolved quite a bit during development from my initial, somewhat nebulous idea of what I wanted to create, and the end result is, if I may say so, a pretty fun little game. 

Playthrough Videos: 

[MOON - Easy Mode](https://www.youtube.com/watch?v=-dPFk8cTcmc)

[MOON - Hard Mode](https://www.youtube.com/watch?v=ibVner-STJE)

---
# Overview and Gameplay
The game itself is fairly simple. The premise, as shown during the splash screen, is that you are stranded on a strange moon and must fight past the dreaded Moonbots to reach your escape pod. By destroying the Moonbots, you are harvesting the energy needed to power your pod and escape. There are three levels to complete, each of which should take less than 5 minutes on Easy mode, though Hard Mode is (I think) quite a bit more challenging and may take a few tries. 

## Player
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/char_jump.png "char_jump")


The player sprite is a somewhat Master Chief-inspired character in dark red armor, armed with unlimited ammunition and an ability to jump much higher than you or I. 
The player has five ‘lives’ per level, represented by small 'moon' orbs at the upper right of the screen. 

![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/lifeOrbs.png "lifeOrbs")

Each time the player is shot by an enemy projectile, the life counter depletes by one. The player dies if the life orbs are fully depleted, or if they fall off a platform to the bottom of the screen. Each time the player dies during gameplay, the option is given to either retry the level or restart the game. 

## Moonbots
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/moonbot_sprite.png "moonbot_sprite")


The Moonbots are scattered throughout each level and can be defeated with a single shot. When the player is within a bot's targeting range, the bot will begin flashing to indicate that it is in 'attack mode' and fire its 'lasers' at regular intervals. While the player's weapon shoots strictly horizontally, the bots' projectiles are fired toward the player's position using a rough implementation of Bresenham's line drawing algorithm (adapted from Project F's "Lines and Triangles" post[^1]) to calculate the path. Each level also has a ‘boss’ Moonbot at the end, which can only be killed by three headshots. 

In Hard Mode, the Moonbots have a wider target range (they'll start shooting at you sooner) and the timer used to control their rate of fire is reduced by half, so they fire roughly twice as quickly. 

## Controls 

The player has the following controls available during gameplay:
* Forward - Map scrolls from right to left
* Reverse - Map scrolls from left to right
* Jump - Player jumps roughly 1.5 times their height
* Fire - Player's weapon is fired
* Reset - The game is reset to the beginning splash screen 

The controls are implemented such that if the jump button is held down, the player will jump again each time they land, or if the fire button is held down, the weapon will continue to fire projectiles. Several options for interfacing with the Basys-3 are built into the game, as detailed below.

---
# Hardware

## FPGA
The target board for this project was the Basys-3, a popular development board for FPGA projects. The .xdc constraints file included in the repo is specifically for this board and will need to be modified if a different board is targeted. The game was also designed with Basys-3's 100 MHz clock speed in mind. The game may require modification to work at slower speeds - the VGA clock speed of ~ 25 MHz would likely be the minimum viable clock speed. The game is designed to extrapolate and render the maps in real time from a small amount of data, so the ROMs need to be accessed and their data interperetted in real time before each pixel is drawn. This is discussed in greater detail in the included documentation.

## Control Configurations
The top module of the game logical ORs together three different input options to give flexibility in how the game is played. 

### On-board Buttons
The most basic way to play the game is using the five on-board buttons of the Basys-3. The buttons inputs are run through a synchronizer/debounce module prior to use. 
* BTNR = Forward 
* BTNL = Reverse
* BTNU = Jump
* BTNC = Fire
* BTND = Reset

![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/BasysControls.png "BasysControls")  
Basys-3 image from here [^2]

### External Buttons 
During development, the small on-board buttons of the Basys-3 began to feel uncomfortable on the fingers, so I added the option to use external buttons. The Basys-3 has four banks of 'PMOD' connectors that can be used to connect peripherals to the board. I put together a small breadboard controller to use during testing with some larger buttons. The button inputs to the top module are set up to be active low. My breadboard controller had pull-up resistors, but I've since set up the .xdc file is to use the Basys-3's onboard pull-up resistors on the pins. Note - there is no pin set on the PMOD connector for an external reset button. 

![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/ButtonControls.png "ButtonControls")

PMOD diagram from the Basys-3 Reference Manual[^3]

### Game Controller
The next couple sections may sound like an Adafruit ad, sorry. 

As I was wrapping up development, I wanted to be able to transport the game without having a whole jumble of wires and a breadboard to worry about. I found [this](https://www.adafruit.com/product/6285 "USB Game Controller with SNES-like Layout") SNES-style controller on Adafruit. I ended up ordering a controller and an [Adafruit Feather RP2040](https://www.adafruit.com/product/5723 "Adafruit Feather RP2040 with USB Type A Host") so that I could use Adafruit's pre-built USB libraries for the controller. The game controller, being an HID device, cannot be easily interfaced with the Basys-3 directly; the Basys's micro-USB port goes straight to an FTDI USB-UART bridge and the USB-A port goes to an on-board microcontroller that is programmed specifically to send PS/2 codes from a mouse or keyboard to the FPGA. I implemented a UART module on the Basys-3 and I use one of the Feather's UART pins to transmit a single byte containing the status of all the controller's buttons to the JB4 PMOD pin.

![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/GameController.png "Controller Hookup")

The button assignments for the controller are shown below:  
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/ControllerControls.png "Controller Layout")  

I've included the modified source [code](https://github.com/dstn-m/Moon_Game/tree/main/moon_gamepad) for the game controller in the repo on the off-chance that anyone wants to use a similar scheme for interfacing with the Basys-3. Adafruit provides [documentation](https://learn.adafruit.com/usb-game-controller-with-snes-like-layout/arduino) on how to configure the Arduino IDE for the Feather RP2040.

## Monitor
A monitor is obviously required to play the game. The Basys-3 has an onboard VGA jack, and the game is built around VGA timing (see the Basys-3 manual for more detail on how VGA works - pg. 11 [^3]). Luckily I have an old VGA monitor, which is likely becoming less common these days.  

Other FPGA development boards, such as the [Boolean Board](https://www.amd.com/en/corporate/university-program/aup-boards/realdigital-boolean-board.html) that we used in one of my elective courses, have onboard HDMI ports. I expect that Moon can be modified to work on one of these by inserting a VGA-to-HDMI IP core into the top level of the design.  

If, however, you have a development board with a VGA port but no monitor, an inexpensive VGA-to-HDMI converter will do (make sure it supports 640x480 resolution). I purchased [this](https://www.adafruit.com/product/3535) (yes, yet another Adafruit product) to make the game more portable without dragging my monitor around. The only modification I had to make to the game was to initialize the VGA code in a blanking region instead of the display region, otherwise the display area was not well-centered in the screen using this device. The VGA-to-HDMI converter has a USB mini-B connector for power, so I ended up getting [this](https://www.adafruit.com/product/2998) mini USB hub to power both the Feather RP2040 and the converter from the Basy-3's J2 USB port. The converter also has the bonus of a 3.5mm audio input jack which will inject audio into the HDMI output and play it on the TV. Which brings me to the next topic...

## Audio
I had not initially planned on adding audio to the game, but decided when coming back to the project after a long hiatus that it would be a fun feature to add. I wanted to be able to play actual audio, not just basic square wave frequencies.  

I experimented in [Octave](https://octave.org/) first (free MATLAB-eque program) with different sample rates and bit-depths. I was hoping to get away with a sample rate lower than 20 kHz to conserve memory, but with a PWM-based system the sample frequency overpowered any audio. I ended up creating a basic variable-duty-cycle PWM DAC running at a 20 kHz sample rate and a PWM clock speed of 5 MHz. I wrote a very short soundtrack (two seconds long) in [Tuxguitar](https://www.tuxguitar.app/) with some basic midi instruments which is on loop in the game, and two smaller audio files for the player's weapon and jump sounds. I used Octave to convert the audio .wav files into 8-bit binary which was then loaded into Verilog block RAM modules. I believe the two-second soundtrack file, which is about 40 kilobytes, takes up more block memory than just about everything else in the game. Any significant expansions of the game in the future may require reducing the size of the audio files. The bots also make sound when they fire their weapons - in the interest of space, I created a pseudo-random noise generator using a linear-feedback shift register. Audio is output from the JB10 PMOD pin.  

If the Adafruit VGA-to-HDMI converter is not an option, the audio can also be played (albeit quietly) with a piezo buzzer, or you can devise some other solution. I had success wiring up a TRS and playing the audio through a powered bluetooth speaker with TRS input, for example. 

## My Final Hardware Configuration
I've stuck everything onto an acrylic sheet for ease of transport:  
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/SystemHardware.png "Hardware")

Here is a basic connection diagram:  
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/BasysControls-SystemHookup.png "Connection Diagram")

---
# Play the Game
If you want to play the game as-is, you can simply download the .bit or .bin files from the repo and load them onto your Basys-3 using Vivado or Digilent Adept. I have my Vivado project set up to load the FPGA's flash memory with the .bin file and program it through the QSPI interface so that I don't need to reload the game from my PC every time I turn the FPGA on. You can also, of course, download all the files, build your own project in Vivado, and make changes to the game. If you'd like to learn more about how the game works, I've included a .pdf in the repo that goes more in-depth on the design. I've also provided tools to build your own maps, which is the easiest customization to make. 

That just about covers all the basics for how to load and play the game using the hardware configuration of your choice. Thanks for reading!


# Disclaimer
All content in this repo is provided for educational and informational purposes only. Code examples are provided as-is, without warranty of any kind.

---
# References
[^1]: https://projectf.io/posts/lines-and-triangles/
[^2]: https://digilent.com/shop/basys-3-amd-artix-7-fpga-trainer-board-recommended-for-introductory-users/?srsltid=AfmBOooopcDwAH0IDJIaRAGq0ALivm3Vpzm85vPvwjVy1QBNcd1URQaB
[^3]: https://digilent.com/reference/_media/basys3:basys3_rm.pdf?srsltid=AfmBOorPsf6HOt3mz2jzg8-VNinR_mNnfypLPfIOl51h1_GMnk1WGchj 

