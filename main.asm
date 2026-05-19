.dseg                        ; switch to data memory 1
.org 0x100                   ; from address 0x100 (do not use addresses 0 - 0x100)

flag: .byte 1                ; reserving space for 1 byte
dd:   .byte 1     ; hundredths 0-99
ss:   .byte 1     ; seconds 0-59
mm:   .byte 1     ; minutes 0-59
running: .byte 1      ; stopwatch is running  0 = stop, 1 = running
 ; 0 = no button
 ; 1 = start
 ; 2 = stop
 ; 3 = reset
current_button:  .byte 1 ; edge-detection
previous_button: .byte 1

.cseg                        ; switch to program memory
; subroutines for work with the display
.org 0x1000
.include "printlib.inc"

; Program start - after reset
.org 0
    jmp start
.org 0x16                    ; 2
    jmp interrupt

.org 0x100
    
init_button:
    push r16
    ; enable AD converter and set pre-divider
    ; (set the ADEN bit in memory at address ADCSRA without affecting the other bits) 1
    lds r16, ADCSRA
    ori r16, (1<<ADEN) | (0b010<<ADPS0); 2
    sts ADCSRA, r16

    ; set reference voltage (0b01<<REFS0)
    ; set output alignment to the left (1<<ADLAR) 3
    ldi r16, (0b01<<REFS0) | (1<<ADLAR); 4
    sts ADMUX, r16

    pop r16
    ret
    
read_button:
    ; Starting the AD converter conversion:
    push r16
    lds r16, ADCSRA
    ori r16, (1<<ADSC)
    sts ADCSRA, r16
    
wait_adc:
    ; Waiting for the transfer to complete:
    lds r16, ADCSRA
    andi r16, (1<<ADSC)      ; ADCSRA = 11000010,    1<<ADSC = 01000000
    cpi r16, (1<<ADSC)
    breq wait_adc
    
    ; Loading the result:
    lds r16, ADCH
    andi r16, $F0
    
    cpi r16, 144
    brne check_stop
    
    ldi r20, 1
    sts current_button, r20
    pop r16
    ret
    
check_stop:
    cpi r16, 16
    brne check_reset
    
    ldi r20, 2
    sts current_button, r20
    pop r16
    ret
    
check_reset:
    cpi r16, 48
    brne check_no_button
    
    ldi r20, 3
    sts current_button, r20
    pop r16
    ret
 
check_no_button:
    ldi r20, 0
    sts current_button, r20
    pop r16
    ret

start:
    ; Initialization of the display
    call init_disp
    ; Initialization of the timer interrupt
    call init_int
    ; Init button
    call init_button

    ldi r16, 0               ; 3
    sts flag, r16
    sts dd, r16
    sts ss, r16
    sts mm, r16
    sts running, r16
    sts current_button, r16
    sts previous_button, r16
    
    ldi r16, '0'
    ldi r17, 0
    call show_char
    
    ldi r16, '0'
    ldi r17, 1
    call show_char
    
    ldi r16, ':'
    ldi r17, 2
    call show_char
    
    ldi r16, '0'
    ldi r17, 3
    call show_char
    
    ldi r16, '0'
    ldi r17, 4
    call show_char
    
    ldi r16, ':'
    ldi r17, 5
    call show_char
    
    ldi r16, '0'
    ldi r17, 6
    call show_char
    
    ldi r16, '0'
    ldi r17, 7
    call show_char

main_loop:
    lds r20, flag
    cpi r20, 0               ; loading and testing the flag value
    breq main_loop           ; if there is no flag -> return to the start of the loop
                             ; there is the flag
    ldi r20, 0               ; clear the flag
    sts flag, r20
    
    ; reading button every 10ms, so super short presses might not count
    call read_button
    
    ; debounce
    lds r16, current_button
    call debounce_delay
    call read_button
    lds r17, current_button
    cp r16, r17
    breq continue
    rjmp count_time
continue:
    ; edge-detection
    lds r16, current_button
    lds r17, previous_button
    cp r16, r17
    brne handle_new_button_click
    rjmp count_time
    
; 255 * 3 * 255 = 195075 clock cycles
; 195,000 / 16,000,000 ? 0.012 s
debounce_delay:
    push r20
    push r21
    ldi r21, 255
wait2:
    ldi r20, 255
wait:
    dec r20
    brne wait
    dec r21
    brne wait2
    pop r20
    pop r21
    ret
    
handle_new_button_click:
    lds r16, current_button
    
    cpi r16, 0
    breq no_button_pressed
    
    cpi r16, 1
    breq start_button_pressed
    
    cpi r16, 2
    breq stop_button_pressed
    
    cpi r16, 3
    breq reset_button_pressed
    
    call store_prev_button
    rjmp count_time
    
no_button_pressed:
    call store_prev_button
    rjmp count_time
    
start_button_pressed:
    ldi r20, 1
    sts running, r20
    
    call store_prev_button
    rjmp count_time
    
stop_button_pressed:
    ldi r20, 0
    sts running, r20
    
    call store_prev_button
    rjmp count_time
    
reset_button_pressed:
    ldi r20, 0
    sts mm, r20
    sts ss, r20
    sts dd, r20
    sts running, r20
    
    call store_prev_button
    rjmp update_display
    
store_prev_button:
    push r16
    lds r16, current_button
    sts previous_button, r16
    pop r16
    ret
    
count_time:
    lds r16, running
    cpi r16, 0
    brne skip
    rjmp main_loop

skip:
    ; one hundredth passed
    lds r16, dd
    inc r16
    cpi r16, 100
    brlo save_dd

    clr r16
    sts dd, r16
    lds r16, ss
    inc r16
    cpi r16, 60
    brlo save_ss
    
    clr r16
    sts ss, r16
    lds r16, mm
    inc r16
    cpi r16, 60
    brlo save_mm

    clr r16
    
save_mm:
    sts mm, r16
    rjmp update_display

save_ss:
    sts ss, r16
    rjmp update_display

save_dd:
    sts dd, r16
    rjmp update_display

update_display:
    ; print MM:SS:DD
    lds r16, mm
    ldi r17, 0
    call print_2_digits
    
    ldi r16, ':'
    ldi r17, 2
    call show_char
    
    lds r16, ss
    ldi r17, 3
    call print_2_digits
    
    ldi r16, ':'
    ldi r17, 5
    call show_char
    
    lds r16, dd
    ldi r17, 6 
    call print_2_digits
    
    rjmp main_loop
    
; input: r16 = number 0..99
; input: r17 = display position for tens
print_2_digits:
    ; push = save old value
    push r18
    push r19
    push r20

    clr r18          ; tens

divide10:
    cpi r16, 10
    brlo done_div
    subi r16, 10
    inc r18
    rjmp divide10

done_div:
    ; r18 = tens, r16 = ones

    mov r19, r16     ; save ones

    mov r16, r18
    ldi r20, '0'
    add r16, r20
    call show_char

    inc r17
    mov r16, r19
    ldi r20, '0'
    add r16, r20
    call show_char

    ; pop = restore old value
    pop r20
    pop r19
    pop r18
    ret

end: jmp end

init_int:                    ; 5
    push r16
    cli                      ; global interrupt disable

    ; clear the current value of the TCNT1 timer/counter
    ;    (so that the first second does not start midway through a second)
    ; Do not change the order of storing TCNT1H and TCNT1L
    ;     - the value might not be stored correctly!
    clr r16
    sts TCNT1H, r16
    sts TCNT1L, r16

    ; interrupt enable when the TCNT1 timer/counter reaches the OCR1A value
    ldi r16, (1<<OCIE1A)
    sts TIMSK1, r16

    ; set to clear the TCNT1 counter when it reaches the OCR1A value (1<<WGM12)
    ; set pre-divider to 64 (0b011<<CS10 - bits CS12, CS11 and CS10 are consecutive)
    ldi r16, (1<<WGM12) | (0b011<<CS10)
    sts TCCR1B, r16

    ; setting of OCR1A, i.e., the resulting cut-off frequency
    ; interrupt frequency = frequency of chip 328P / pre-divison / (OCR1A+1)
    ; the frequency of the 328P chip is 16 MHz, i.e. 16 000 000
    ; the pre-divider is set to 64
    ; we want the interruption frequency to be 100 Hz
    ; OCR1A = (frequency of chip 328P / pre-divison / interrupt frequency) - 1
    ; OCR1A = (16000000 / 64 / 100) - 1
    ; OCR1A = 2499
    ; 16bit value must be set in two registers OCR1AH:OCR1AL
    ; high(2499)              ; 6
    ; low(2499)
    ; Do not change the order of storing TCNT1H and TCNT1L
    ;     - the value might not be stored correctly!
    
    ldi r16, high(2499)
    sts OCR1AH, r16
    ldi r16, low(2499)
    sts OCR1AL, r16

    ; disable interrupt from buttons
    clr r16
    out EIMSK, r16

    sei                     ; global interrupt enable
    pop r16
    ret

interrupt:                  ; 6
    ; store register and SREG
    push r16
    in r16, SREG
    push r16

    ; set the flag
    ldi r16, 1
    sts flag, r16

    ; restore SREG and register
    pop r16
    out SREG, r16
    pop r16
    reti                ;
