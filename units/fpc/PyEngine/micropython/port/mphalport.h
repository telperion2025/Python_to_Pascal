// The hardware layer of the core, as far as a program has one: pasmp.c and
// the Pascal unit MicroPyEngine supply the rest.
#define mp_hal_pin_obj_t
#define mp_hal_set_interrupt_char(c) ((void)(c))
#define mp_hal_readline pasmp_readline
struct _vstr_t;
int pasmp_readline(struct _vstr_t *line, const char *prompt);
