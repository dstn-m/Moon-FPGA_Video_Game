# MOON – an FPGA side-scroller video game
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/blood_moon.png "blood_moon")
    
---
# Introduction
In this project, I designed and implemented an original old-school sidescroller-style video game in Verilog called MOON, complete with sprites and map tiles drawn in MS Paint. I was initially inspired to begin this project by one of my elective courses during my electrical engineering studies in which we recreated a simple Wario-ware style video game in VHDL. I wanted to do something a bit more complex and refamiliarize myself with Verilog, which I’d used in a previous class and a little bit during my co-op. I started developing MOON in 2023 and have worked at it in irregular intervals in my spare time between other projects. It’s evolved quite a bit during development from my initial, somewhat nebulous idea of what I wanted to create, and the end results is, if I may say so, a pretty fun little game. 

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


The Moonbots are scattered throughout each level and can be defeated with a single shot. When the player is within a bot's targetting range, it will begin flashing to indicate that it is in attack mode and fire its 'lasers' at regular intervals. While the player's weapon shoots strictly horizontally, the bots' projectiles are fired toward the player's position using a rough implementation of Bresenham's line drawing algorithm to calculate the path. Each level also has a ‘boss’ Moonbot at the end, which can only be killed by three headshots. 

In Hard Mode, the Moonbots have a wider target range (they'll start shooting at you sooner) and the timer used to control their rate of fire is reduced by half, so they fire roughly twice as quickly. 

## Controls 

The player has the following controls available during gameplay:
* Forward Map scrolls from right to left
* Reverse - Map scrolls from left to right
* Jump - Player jumps roughly 1.5 times their height
* Fire - Player's weapon is fired
* Reset - The is reset to the beginning splash screen 
The controls are implemented such that if the jump button is held down, the player will jump again each time they land, or if the fire button is held down, the weapon will continue to fire projectiles. Several options for interfacing with the Basys-3 are built into the game, as detailed below.

---
# Hardware

## FPGA
The target board for this project was the Basys-3, a popular development board for FPGA projects. The .xdc constraints file included in the repo is specifically for this board and will need to be modified if a different board is targetted. The game was also designed with Basys-3's 100 MHz clock speed in mind. The game may require modification to work at slower speeds - the VGA clock speed of ~ 25 MHz would likely be the minimum viable clock speed. The game is designed to extrapolate and render the maps in real time from a small amount of data, so the ROMs need to be accessed and their data interperetted in real time before each pixel is drawn. This is discussed in greater detail in the included documentation.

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
Source[^1]

### External Buttons 
During development, the small on-board buttons of the Basys-3 began to feel uncomfortable on the fingers, so I added the option to use external buttons. The Basys-3 has four banks of 'PMOD' connectors that can be used to connect peripherals to the board. I put together a small breadboard controller to use during testing with some larger buttons. The button inputs to the top module are set up to be active low. My breadboard controller had pull-up resistors, but I've since set up the .xdc file is to use the Basys-3's onboard pull-up resistors on the pins. Note - there is no pin set on the PMOD connector for an external reset button. 

![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/ButtonControls.png "ButtonControls")

PMOD diagram from the Basys-3 Reference Manual[^2]

### Game Controller
The next couple sections may sounds like an Adafruit ad, sorry. 

As I was wrapping up development, I wanted to be able to transport the game without having a whole jumble of wires and a breadboard to worry about. I found [this](https://www.adafruit.com/product/6285 "USB Game Controller with SNES-like Layout") SNES-style controller on Adafruit. I neglected to thoroughly read the documentation and tried interfacing directly with the Basys-3's J2 USB-host connector, which did not work. I then learned that J2 is meant specifically for keyboards or mice, and interfaces with an on-board microcontroller to output PS/2 code to the FPGA. I thought a keyboard might be a good controller, so I developed a PS/2 module instead. I was able receive the proper keycodes, and I implemented a UART controller as well to send the keystrokes to a serial monitor. The trouble was that the microcontroller seemed to reset my keyboard anytime I stopped typing for more than a second, and I was not able to find a workaround. I dug around online and saw that other people have had this issue as well with newer keyboards - I guess they just don't always play nice with the Basys-3. I definitely didn't want the keyboard to cut out in the middle of gameplay, so I pursued other solutions.

All this work was not in vain; it was a good learning experience, and the UART controller came in handy. I pivoted back to the game controller and ordered an [Adafruit Feather RP2040](https://www.adafruit.com/product/5723 "Adafruit Feather RP2040 with USB Type A Host") so that I could use Adafruit's pre-built libraries for the controller. I use one of the Feather's UART pins to transmit a single byte containing the status of all the controller's buttons to the Basys-3's JB4 pin.

![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/GameController.png "Controller Hookup")


# Sources
[^1]: https://digilent.com/shop/basys-3-amd-artix-7-fpga-trainer-board-recommended-for-introductory-users/?srsltid=AfmBOooopcDwAH0IDJIaRAGq0ALivm3Vpzm85vPvwjVy1QBNcd1URQaB
[^2]: https://digilent.com/reference/_media/basys3:basys3_rm.pdf?srsltid=AfmBOorPsf6HOt3mz2jzg8-VNinR_mNnfypLPfIOl51h1_GMnk1WGchj
