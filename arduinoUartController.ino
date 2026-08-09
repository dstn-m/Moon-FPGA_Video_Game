#define F_KEY 0x66  //    = 0110_0110
#define J_KEY 106   // 6A = 0110_1010
#define N_KEY 110   // 6E = 0110_1110
#define NL 10

#define FIRE_BTN      2
#define L_BTN         3
#define UP_BTN        4
#define R_BTN         5

#define F_HIGH        0x46  //  'F'
#define F_LOW         0x66  //  'f'
#define L_BTN_HIGH    0x4C  //  'L'
#define L_BTN_LOW     0x6C  //  'l'
#define UP_BTN_HIGH   0x55  //  'U'
#define UP_BTN_LOW    0x75  //  'u'
#define R_BTN_HIGH    0x52  //  'R'
#define R_BTN_LOW     0x72  //  'r'

#define F_MASK        0b00000010  // fire btn is bit 1
#define L_MASK        0b00000100  // left btn is bit 2
#define U_MASK        0b00001000  // up btn is bit 3
#define R_MASK        0b00010000  // right btn is bit 4

uint16_t fire_btn_db  = 0,
         left_btn_db  = 0,
         up_btn_db    = 0,
         right_btn_db = 0;
         
bool check_btns = false;

uint8_t btn_msg = 0x60; // initialize with an ascii-compatible value for debugging

void setup() {
  // put your setup code here, to run once:
  Serial.begin(115200); // enable UART @ 115200 baud

  // set btns as input, wired as active low
  pinMode(FIRE_BTN,   INPUT);
  pinMode(L_BTN,      INPUT);
  pinMode(UP_BTN,     INPUT);
  pinMode(R_BTN,      INPUT);
  
  setupTimerInt();

}

void loop() {

  if(check_btns == true) {        
    check_btns = false;    
    buttonScan();
  }  
}

void buttonScan(){
  // bitshift debounce 
  fire_btn_db   = (fire_btn_db  << 1) | digitalRead(FIRE_BTN);
  left_btn_db   = (left_btn_db  << 1) | digitalRead(L_BTN);
  up_btn_db     = (up_btn_db    << 1) | digitalRead(UP_BTN);
  right_btn_db  = (right_btn_db << 1) | digitalRead(R_BTN);

  // set bit high for each pressed button,
  // else clear bit
  if(fire_btn_db == 0x0000)
    btn_msg |=  F_MASK;   
  else
    btn_msg &=~ F_MASK; 
  if(left_btn_db == 0x0000)
    btn_msg |=  L_MASK;  
  else
    btn_msg &=~ L_MASK;    
  if(up_btn_db == 0x0000)
    btn_msg |=  U_MASK; 
  else
    btn_msg &=~ U_MASK;  
  if(right_btn_db == 0x0000)
    btn_msg |=  R_MASK;   
  else
    btn_msg &=~ R_MASK;

  Serial.write(btn_msg);
  //Serial.write('\n');   
}

void setupTimerInt(){
  // thanks to https://www.instructables.com/Arduino-Timer-Interrupts/ 
  // used as a quick reference for setting the interrupt registers

  // stop interrupts
  cli();
  // set timer1 interrupt every 5 ms for debouncing
  // clear TCCR1A/B registers
  TCCR1A = 0;   
  TCCR1B = 0;
  // init count at 0
  TCNT1  = 0;
  // set compare match register to 200hz 
  // = (16*10^6) / (200*1024) - 1 (must be <65536)
  OCR1A = 77;
  // turn on CTC mode
  TCCR1B |= (1 << WGM12);
  // Set CS10 and CS12 bits for 1024 prescaler
  TCCR1B |= (1 << CS12) | (1 << CS10);  
  // enable timer compare interrupt
  TIMSK1 |= (1 << OCIE1A);
  // enable interrupts
  sei(); 
}

ISR(TIMER1_COMPA_vect){  //change the 0 to 1 for timer1 and 2 for timer2
   //interrupt commands here
   check_btns = true; 
}
