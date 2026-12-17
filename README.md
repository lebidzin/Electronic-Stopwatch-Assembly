Electronic stopwatch for AVR microcontrollers. The display shows time information in the decimal system in the form MM:SS:DD, where MM are minutes, SS are seconds, DD are hundredths of seconds.

The stopwatch is controlled by buttons. 3 different buttons mean START, STOP and RESET.

The microprocessor is clocked at a frequency of 16 MHz. Timer Interrupts are used to measure time accurately.
Read multiple buttons through a single ADC input
Implemented debounce and edge detection to prevent unintended repeated presses

Written in AVR Assembly for the ATmega328P / Arduino Uno.

The code is in **main.asm**

Atmel AVR User manual + Instruction set - https://robotics.ee.uwa.edu.au/nano/doc/Atmel-AVR-InstructionSet.pdf
