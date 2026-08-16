///////////////////////////////////////////////////////////////////////
/* MOON_GAMEPAD.INO
 * Adapted from snes_gamepad_simpletest.ino, found here:
 * https://learn.adafruit.com/usb-game-controller-with-snes-like-layout/arduino
 *
 * 
 * The game controller is plugged into the USB-A port of the RP2040 Feather board
 * from Adafruit, with the USB-C port being used for power. The GPIO0 (TX0) pin of 
 * the Feather is used to transmit the state of the controller over UART to the 
 * BASYS-3 FPGA. This pin's UART is tied to the 'Serial1' command, thus 
 * the use of Serial1.write rather than Serial.write. Most of the Serial.write 
 * commands from the original code have been commented out or removed so that they
 * do not consume clock cycles. 
 *
 * One additional note: the above link states that, at the time of writing, a USB Hub
 * breakout is required to interface the Feather with the controller. That was not the 
 * case at the time of this writing; the controller was interfaced directly with the 
 * Feather. The most recent libraries were installed per the
 * instructions to set up the Feather. The code does generate warnings when compiled,
 * but this doesn't seem to have an effect on the operation. It did seem to work better
 * with the libraries installed in a local directory by setting the sketchbook location
 * to be the local project folder (File > Preferences > Sketchbook Location) 
 *
 * The code is set up such that:
 * D-pad up/A/B     = player jump
 * D-pad left       = player reverse
 * D-pad right      = player forward
 * X/Y              = player weapon
 * Start            = reset game 
 *
 * 08-15-2026
 *
 *
 * Controller purchased here: https://www.adafruit.com/product/6285
 * RP2040 Feather purchased here: https://www.adafruit.com/product/5723
 */
///////////////////////////////////////////////////////////////////////
///////////////////////////////////////////////////////////////////////

// SPDX-FileCopyrightText: 2025 Tim Cocks for Adafruit Industries
//
// SPDX-License-Identifier: MIT

/*********************************************************************
 Adafruit invests time and resources providing this open source code,
 please support Adafruit and open-source hardware by purchasing
 products from Adafruit!

 MIT license, check LICENSE for more information
 Copyright (c) 2019 Ha Thach for Adafruit Industries
 All text above, and the splash screen below must be included in
 any redistribution
*********************************************************************/

/* This example demonstrates use of usb host with a SNES-like game controller
 * - Host depends on MCU:
 *   - rp2040: bit-banging 2 GPIOs with Pico-PIO-USB library (roothub port1)
 *
 * Requirements:
 * - For rp2040:
 *   - Pico-PIO-USB library
 *   - 2 consecutive GPIOs: D+ is defined by PIN_USB_HOST_DP, D- = D+ +1
 *   - Provide VBus (5v) and GND for peripheral
 *   - CPU Speed must be either 120 or 240 MHz. Selected via "Menu -> CPU Speed"
 */


/*---------MOON -----------------*/
// macros for Moon game 
#define XY_MASK       0b00000010  // fire is bit 1, use X/Y bnts
#define L_MASK        0b00000100  // left btn is bit 2  - DPAD
#define U_MASK        0b00001000  // up btn is bit 3    - DPAD or A/B btns
#define R_MASK        0b00010000  // right btn is bit 4 - DPAD
#define STRT_MASK     0b10000000  // reset btn - use START key
#define CLR_MASK      0b10011111  // clear all set bits

/*---------ADAFRUIT-----------------*/
// USBHost is defined in usbh_helper.h
#include "usbh_helper.h"
#include "tusb.h"
#include "Adafruit_TinyUSB.h"
#include "gamepad_reports.h"

// HID report descriptor using TinyUSB's template
// Single Report (no ID) descriptor
uint8_t const desc_hid_report[] = {
    TUD_HID_REPORT_DESC_GAMEPAD()
};

// USB HID object
Adafruit_USBD_HID usb_hid;

// Report payload defined in src/class/hid/hid.h
// - For Gamepad Button Bit Mask see  hid_gamepad_button_bm_t
// - For Gamepad Hat    Bit Mask see  hid_gamepad_hat_t
hid_gamepad_report_t gp;

bool printed_blank = false;


/*---------MOON------------------*/
// btn_msg is a 1-byte message to be 
// sent over UART to the FPGA which 
// communicates the state of the buttons.
// It is initialized to 0x60, which is an
// ascii-readable value, making it easy to 
// verify that the correct messages are sent
// via the serial monitor
uint8_t btn_msg = 0x60; 

/*-------------------------------*/
void setup() {
  
/*---------ADAFRUIT-----------------*/  
  Serial.begin(115200);
  
  Serial1.begin(115200);
  // configure pio-usb: defined in usbh_helper.h
  rp2040_configure_pio_usb();

  // run host stack on controller (rhport) 1
  USBHost.begin(1);
  delay(3000);

}

void loop() {
  USBHost.task();
  Serial.flush();
  Serial1.flush();
}

//--------------------------------------------------------------------+
// HID Host Callback Functions
//--------------------------------------------------------------------+

void tuh_hid_mount_cb(uint8_t dev_addr, uint8_t instance, uint8_t const* desc_report, uint16_t desc_len)
{
  //Serial.printf("HID device mounted (address %d, instance %d)\n", dev_addr, instance);
  ;

  // Start receiving HID reports
  if (!tuh_hid_receive_report(dev_addr, instance))
  {
    //Serial.printf("Error: cannot request to receive report\n");
    ;
  }
}

void tuh_hid_umount_cb(uint8_t dev_addr, uint8_t instance)
{
  //Serial.printf("HID device unmounted (address %d, instance %d)\n", dev_addr, instance);
  ;
}

void tuh_hid_report_received_cb(uint8_t dev_addr, uint8_t instance, uint8_t const* report, uint16_t len) {

    if (report[BYTE_DPAD_LEFT_RIGHT] != DPAD_NEUTRAL ||
        report[BYTE_DPAD_UP_DOWN] != DPAD_NEUTRAL ||
        report[BYTE_ABXY_BUTTONS] != BUTTON_NEUTRAL ||
        report[BYTE_OTHER_BUTTONS] != BUTTON_MISC_NEUTRAL){

      printed_blank = false;

      debug print report data
      /*
       Serial.print("Report data: ");
       for (int i = 0; i < len; i++) {
         Serial.print(report[i], HEX);
         Serial.print(" ");
       }
       Serial.println();
       */
      // set/clear message bits when button data received 
      if (report[BYTE_DPAD_LEFT_RIGHT] == DPAD_LEFT){
          btn_msg |=  L_MASK;
          btn_msg &=~ R_MASK;
      }else  if (report[BYTE_DPAD_LEFT_RIGHT] == DPAD_RIGHT){
          btn_msg |=  R_MASK;
          btn_msg &=~ L_MASK;  
      }
      else{
        btn_msg &=~ (R_MASK | L_MASK);  
      }
      if (report[BYTE_DPAD_UP_DOWN] == DPAD_UP){
          btn_msg |=  U_MASK;
      }         
      else if ((report[BYTE_ABXY_BUTTONS] & BUTTON_A) == BUTTON_A){

          btn_msg |=  U_MASK; 
      }
      else if ((report[BYTE_ABXY_BUTTONS] & BUTTON_B) == BUTTON_B){
          btn_msg |=  U_MASK;        
      }      
      else 
          btn_msg &=~  U_MASK;      
      if ((report[BYTE_ABXY_BUTTONS] & BUTTON_X) == BUTTON_X){
          btn_msg |=  XY_MASK;   
      }      
      else if ((report[BYTE_ABXY_BUTTONS] & BUTTON_Y) == BUTTON_Y){
          btn_msg |=  XY_MASK;   
      }
      else 
          btn_msg &=~ XY_MASK; 
      if ((report[BYTE_OTHER_BUTTONS] & BUTTON_START) == BUTTON_START){
          btn_msg |= STRT_MASK;
      }
      else 
          btn_msg &=~ STRT_MASK;
    } else {
      if (! printed_blank){
        btn_msg &=~ CLR_MASK;
        printed_blank = true;
      }
    }
    // transmit button message to FPGA
    Serial1.write(btn_msg);

  // Continue to receive the next report
  if (!tuh_hid_receive_report(dev_addr, instance)) {
    ;
  }
}
