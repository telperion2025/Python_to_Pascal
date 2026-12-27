// Arduino Uno running StandardFirmata.hex, serial line on a pty (path on stdout).
// D7 is wired to D8. A0 = 2500 mV, A1 = 1000 mV. An EEPROM is at 0x50 of the I2C bus.
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <libgen.h>
#include <time.h>
#include "sim_avr.h"
#include "sim_hex.h"
#include "avr_ioport.h"
#include "avr_adc.h"
#include "avr_uart.h"
#include "avr_twi.h"
#include "avr_timer.h"
#include "parts/uart_pty.h"
static uart_pty_t pty;
static uint8_t mem[256], reg, sel, first; static avr_irq_t *bus;
static void twi(struct avr_irq_t *i, uint32_t v, void *p) { avr_twi_msg_irq_t m; m.u.v = v;
  if (m.u.twi.msg & TWI_COND_STOP) sel = 0;
  if (m.u.twi.msg & TWI_COND_START) { sel = 0; if ((m.u.twi.addr & 0xfe) == 0xa0) { sel = m.u.twi.addr; first = !(sel & 1);
    avr_raise_irq(bus + TWI_IRQ_INPUT, avr_twi_irq_msg(TWI_COND_ACK, sel, 1)); } }
  if (sel) { if (m.u.twi.msg & TWI_COND_WRITE) { avr_raise_irq(bus + TWI_IRQ_INPUT, avr_twi_irq_msg(TWI_COND_ACK, sel, 1));
      if (first) { reg = m.u.twi.data; first = 0; } else mem[reg++] = m.u.twi.data; }
    if (m.u.twi.msg & TWI_COND_READ) avr_raise_irq(bus + TWI_IRQ_INPUT, avr_twi_irq_msg(TWI_COND_READ, sel, mem[reg++])); } }
static void pin(struct avr_irq_t *i, uint32_t v, void *p) { fprintf(stderr, "PIN %ld %u\n", (long)p, v); }
static void pwm(struct avr_irq_t *i, uint32_t v, void *p) { fprintf(stderr, "PWM %ld %u\n", (long)p, v); }
int main(int c, char **v) {
  avr_t *a = avr_make_mcu_by_name("atmega328p"); avr_init(a); a->frequency = 16000000;
  uint32_t size, start; uint8_t *b = read_ihex_file(v[1], &size, &start);
  memcpy(a->flash + start, b, size); a->pc = start; a->codeend = a->flashend;
  a->avcc = a->aref = a->vcc = 5000;
  uart_pty_init(a, &pty); uart_pty_connect(&pty, '0');
  uint32_t f = 0; avr_ioctl(a, AVR_IOCTL_UART_GET_FLAGS('0'), &f); f &= ~AVR_UART_FLAG_STDIO; avr_ioctl(a, AVR_IOCTL_UART_SET_FLAGS('0'), &f);
  for (int i=0;i<256;i++) mem[i]=i;
  bus = avr_io_getirq(a, AVR_IOCTL_TWI_GETIRQ(0), 0); avr_irq_register_notify(bus + TWI_IRQ_OUTPUT, twi, 0);
  avr_connect_irq(avr_io_getirq(a, AVR_IOCTL_IOPORT_GETIRQ('D'), 7), avr_io_getirq(a, AVR_IOCTL_IOPORT_GETIRQ('B'), 0));
  for (long d = 2; d < 8; d++) avr_irq_register_notify(avr_io_getirq(a, AVR_IOCTL_IOPORT_GETIRQ('D'), d), pin, (void*)d);
  for (long d = 8; d < 14; d++) avr_irq_register_notify(avr_io_getirq(a, AVR_IOCTL_IOPORT_GETIRQ('B'), d-8), pin, (void*)d);
  avr_irq_register_notify(avr_io_getirq(a, AVR_IOCTL_TIMER_GETIRQ('0'), TIMER_IRQ_OUT_PWM1), pwm, (void*)5);
  avr_irq_register_notify(avr_io_getirq(a, AVR_IOCTL_TIMER_GETIRQ('0'), TIMER_IRQ_OUT_PWM0), pwm, (void*)6);
  avr_irq_register_notify(avr_io_getirq(a, AVR_IOCTL_TIMER_GETIRQ('1'), TIMER_IRQ_OUT_PWM0), pwm, (void*)9);
  avr_raise_irq(avr_io_getirq(a, AVR_IOCTL_ADC_GETIRQ, ADC_IRQ_ADC0), 2500);
  avr_raise_irq(avr_io_getirq(a, AVR_IOCTL_ADC_GETIRQ, ADC_IRQ_ADC1), 1000);
  printf("%s\n", pty.pty.slavename); fflush(stdout);
  struct timespec t0; clock_gettime(CLOCK_MONOTONIC, &t0);
  for (;;) { int s = cpu_Running; for (int i=0;i<2000;i++) s = avr_run(a);
    if (s == cpu_Done || s == cpu_Crashed) { fprintf(stderr,"stopped\n"); return 1; }
    struct timespec t; clock_gettime(CLOCK_MONOTONIC,&t);
    double real=(t.tv_sec-t0.tv_sec)+(t.tv_nsec-t0.tv_nsec)*1e-9, sim=a->cycle/16e6;
    if (sim>real+0.002) usleep((sim-real)*1e6); }
}
