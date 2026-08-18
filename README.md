# MOON – an FPGA side-scroller video game
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/blood_moon.png "blood_moon")
    

# Introduction
In this project, I designed and implemented an old-school sidescroller-style video game in Verilog called MOON, complete with sprites and map tiles drawn in MS Paint. In one of my elective courses during my electrical engineering studies, we recreated simple Wario-ware style video games in VHDL, and that was what initially inspired me to start this project. I wanted to do something a bit more complex and refamiliarize myself with Verilog, which I’d used in a previous class and a little bit during my co-op. I started this project in 2023 and have worked at it in isolated bursts when I had time. It’s evolved quite a bit during development from my initial, somewhat nebulous idea of what I wanted to create, and the end results is, if I may say so, a pretty fun little game. 
# Overview
The game itself is fairly simple. The premise, as shown during the splash screen, is that you are stranded on a strange moon and must fight past the dreaded Moonbots to reach your escape pod. By destroying the Moonbots, you are harvesting the energy needed to power your pod and escape. 

The player has unlimited ammunition and five ‘lives’ per level, represented by small moon orbs at the upper right of the screen. 
![alt text](https://github.com/dstn-m/Moon_Game/blob/main/images/lifeOrbs.png "lifeOrbs")

There are three levels to complete, each of which should take less than 5 minutes on Easy mode, though Hard mode is (I think) quite a bit more challenging and may take a few tries. Each level has a ‘boss’ Moonbot at the end, which can only be killed by three headshots, whereas the standard bots are killed by any single shot. 
