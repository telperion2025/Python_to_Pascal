# Give the unix port of MicroPython 1.22.1 the prompt that devices have
# (raw REPL, Ctrl-D as soft reboot).  python3 micropython_prompt.py SOURCES
import sys
root=sys.argv[1]
p=root+'/ports/unix/'
s=open(p+'main.c').read()
i=s.index('STATIC int do_repl(void) {')
s=s[:i]+'''#include "shared/runtime/pyexec.h"
extern char **environ;
STATIC int do_repl(void) {
    mp_hal_stdio_mode_raw();
    if (getenv("MPYRAW")) { pyexec_mode_kind = PYEXEC_MODE_RAW_REPL; }
    for (;;) {
        if (pyexec_mode_kind == PYEXEC_MODE_RAW_REPL) {
            if (pyexec_raw_repl() != 0) { break; }
        } else {
            if (pyexec_friendly_repl() != 0) { break; }
        }
    }
    mp_hal_stdout_tx_str("MPY: soft reboot\\r\\n");
    if (pyexec_mode_kind == PYEXEC_MODE_RAW_REPL) { setenv("MPYRAW", "1", 1); } else { unsetenv("MPYRAW"); }
    char *av[] = {"micropython", "-i", NULL};
    execve("/proc/self/exe", av, environ);
    return 1;
}
STATIC int do_repl_old(void) __attribute__((unused));
'''+s[i:].replace('do_repl(void)','do_repl_old(void)',1)
open(p+'main.c','w').write(s)
m=open(p+'Makefile').read()
m=m.replace('SHARED_SRC_C_EXTRA += readline/readline.c','SHARED_SRC_C_EXTRA += readline/readline.c runtime/pyexec.c')
open(p+'Makefile','w').write(m)
# print() must send \r\n, as devices do
f=root+'/extmod/vfs_posix_file.c'
s=open(f).read()
a=s.index('STATIC mp_uint_t vfs_posix_file_write(')
b=s.index('{',a)+1
s=s[:b]+'''
    if (((mp_obj_vfs_posix_file_t *)MP_OBJ_TO_PTR(o_in))->fd == 1) {
        mp_hal_stdout_tx_strn_cooked(buf, size);
        return size;
    }
'''+s[b:]
open(f,'w').write(s)
