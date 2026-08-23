# MOON – an FPGA side-scroller video game
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/blood_moon.png "blood_moon")
    
---
# Introduction
In this project, I designed and implemented an original old-school sidescroller-style video game in Verilog called MOON, complete with sprites and map tiles drawn in MS Paint. I was initially inspired to begin this project by one of my elective courses during my electrical engineering studies in which we recreated a simple Wario-ware style video game in VHDL. I wanted to do something a bit more complex and refamiliarize myself with Verilog, which I’d used in a previous class and a little bit during my co-op. I started developing MOON in 2023 and have worked at it in irregular intervals in my spare time between other projects. It’s evolved quite a bit during development from my initial, somewhat nebulous idea of what I wanted to create, and the end results is, if I may say so, a pretty fun little game. 

---
# Overview and Gameplay
The game itself is fairly simple. The premise, as shown during the splash screen, is that you are stranded on a strange moon and must fight past the dreaded Moonbots to reach your escape pod. By destroying the Moonbots, you are harvesting the energy needed to power your pod and escape. There are three levels to complete, each of which should take less than 5 minutes on Easy mode, though Hard Mode is (I think) quite a bit more challenging and may take a few tries. 

## Player
The player sprite is a somewhat Master Chief-inspired character in dark red armor, armed with unlimited ammunition and an ability to jump much higher than you or I. 
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/char_jump.png "char_jump")
The player has five ‘lives’ per level, represented by small 'moon' orbs at the upper right of the screen.
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/lifeOrbs.png "lifeOrbs")
Each time the player is shot by an enemy projectile, the life counter depletes by one. The player dies if the life orbs are fully depleted, or if they fall off a platform to the bottom of the screen. Each time the player dies during gameplay, the option is given to either retry the level or restart the game. 

## Moonbots
The Moonbots are scattered throughout each level and can be defeated with a single shot. When the player is within a bot's targetting range, it will begin flashing to indicate that it is in attack mode and fire its 'lasers' at regular intervals. Whereas the player's weapon shoots strictly horizontally, the bots' projectiles are fired toward the player's position using a rough implementation of Bresenham's line drawing algorithm to calculate the path. Each level also has a ‘boss’ Moonbot at the end, which can only be killed by three headshots. 
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/moonbot_sprite.png "moonbot_sprite")

---
#Controls
## FPGA
The target board for this project was the Basys-3, a popular development board for FPGA projects. The .xdc constraints file included in the repo is specifically for this board and will need to be modified if a different board is targetted. The game was also designed with Basys-3's 100 MHz clock speed in mind. The game may require modification to work at slower speeds - the VGA clock speed of ~ 25 MHz would likely be the minimum viable clock speed . The game is designed to extrapolate and render the maps in real time from a small amount of data, so the ROMs need to be accessed and their data interpretted in real time before each pixel is drawn. This is discussed in greater detail in the included documentation.

## Controls 
The player has the following controls available during gameplay:
..* Forward (Map scrolls from right to left)
..* Reverse (Map scrolls from left to right)
..* Jump (Player jumps)
..* Fire (Player's weapon is fired)
The controls are implemented such that if the jump button is held down, the player will jump again each time they land, or if the fire button is held down, the weapon will continue to fire projectiles. Several options for interfacing with the Basys-3 are built into the game, as detailed below.

## Hardware
