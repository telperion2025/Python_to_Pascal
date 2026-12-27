"""Records what CPython's readline module and input() do, for test_Readline.

Usage: python3.12 src/readline_goldens.py > readline_goldens.inc

The Python must have GNU readline (readline.__doc__ tells). Every scene runs a
small program in a terminal of its own, types keys and keeps what the program
wrote to its log: the lines it read, the calls of the completer and of the
hooks. test_Readline runs the same program in Pascal with the same keys.
"""
import os
import pty
import re
import select
import sys
import tempfile
import time

PROGRAM = r'''
import os, readline, signal, sys
log = open(os.environ["RL_LOG"], "w", encoding="utf-8")
mode = os.environ["RL_MODE"].split()
WORDS = ["gr\u00f6\u00dfe", "gr\u00fcn", "print", "private", "os.path", "x y"]
def say(*args):
    log.write("|".join(map(str, args)) + "\n"); log.flush()
def complete(text, state):
    if state == 0:
        say("C", text, readline.get_line_buffer(), readline.get_begidx(),
            readline.get_endidx(), readline.get_completion_type())
        if text == "bad":
            raise ValueError("no")
    found = [w for w in WORDS if w.startswith(text)]
    return found[state] if state < len(found) else None
def show(sub, matches, longest):
    say("D", sub, ",".join(matches), longest)
    if "redraw" in mode:
        readline.redisplay()
def startup():
    say("S")
    if "insert" in mode:
        readline.insert_text("abc ")
    return 0
def pre():
    say("P", readline.get_line_buffer())
if "nocomplete" not in mode:
    readline.set_completer(complete)
    readline.parse_and_bind("tab: complete")
if "show" in mode:
    readline.set_completion_display_matches_hook(show)
if "startup" in mode or "insert" in mode:
    readline.set_startup_hook(startup)
if "pre" in mode:
    readline.set_pre_input_hook(pre)
if "delims" in mode:
    readline.set_completer_delims("/")
if "noauto" in mode:
    readline.set_auto_history(False)
if "vi" in mode:
    readline.parse_and_bind("set editing-mode vi")
say("delims", repr(readline.get_completer_delims()))
n = 0
while True:
    n += 1
    try:
        line = input("N%d> " % n)
    except EOFError as e:
        say("EOF", str(e)); break
    except KeyboardInterrupt:
        say("INT", readline.get_line_buffer()); continue
    say("L", line)
say("H", *[readline.get_history_item(i + 1)
           for i in range(readline.get_current_history_length())])
'''

# the mode, and the keys for each prompt
SCENES = [
    ("", ["hello\r", "\r", "hello\r", "hello\r", "wor\x7f\x7forld\r", "\x04"]),
    ("", ["gr\u00fc\u00df gott\r", "gr\u00f6\x7f\u00fcn\r", "a\u00e4\u4e2d\x02\x02X\r",
          "\x04"]),
    ("", ["pri\tn\t\r", "gr\u00f6\t\r", "os.\t\r", "a gr\u00fc\t b\r", "\x04"]),
    ("show", ["gr\t\t\u00fc\t\r", "p\t\t\r", "\u00e4\u00f6 pr\t\t\r", "\x04"]),
    ("show redraw", ["pri\t\t\r", "\x04"]),
    ("", ["one\r", "two\r", "\x10\r", "\x10\x10\r", "\x1b[A\x1b[Ax\r",
          "\x12ne\r", "\x04"]),
    ("startup", ["a\r", "b\r", "\x04"]),
    ("insert pre", ["def\r", "\x01x\r", "\x15\x04"]),
    ("pre", ["q\r", "\x04"]),
    ("noauto", ["one\r", "two\r", "\x04"]),
    ("nocomplete", ["a\tb\r", "\x04"]),
    ("delims", ["a.pri\t\r", "b/priv\t\r", "x \t\r", "\x04"]),
    ("", ["half\x03", "whole\r", "\x03", "\x04"]),
    ("", ["bad\t\r", "zzz\t\r", "\x04"]),
    ("", ["a b c\x17\x17Z\r", "abc\x01\x0b\x19\x19\r", "\x04"]),
    ("", ["abc def\x1bbX\x1b\x7fY\r", "ab\x14\r", "\x04"]),
    ("vi", ["hello world\x1bbdwix\r", "\x04"]),
    ("", ["  \r", " x \r", "\x04"]),
]


def run(python, mode, keys, source=PROGRAM, prompt="N%d> "):
    """The log of one scene."""
    folder = tempfile.mkdtemp()
    log = os.path.join(folder, "log")
    program = os.path.join(folder, "program.py")
    with open(program, "w", encoding="utf-8") as f:
        f.write(source)
    pid, fd = pty.fork()
    if pid == 0:
        env = {"RL_LOG": log, "RL_MODE": mode, "TERM": "xterm",
               "INPUTRC": "/dev/null", "LC_ALL": "C.UTF-8",
               "PATH": os.environ["PATH"]}
        os.execve(python, [python, "-I", program], env)
    seen = b""

    def wait_for(text):
        nonlocal seen
        end = time.time() + 20
        while text not in seen:
            if not select.select([fd], [], [], end - time.time())[0]:
                raise SystemExit("no %r in %r" % (text, seen))
            seen += os.read(fd, 4096)
        seen = seen[seen.index(text) + len(text):]
    for number, part in enumerate(keys, 1):
        wait_for((prompt % number if "%" in prompt else prompt).encode())
        # Ctrl-C drops what the program has not read yet, so wait for the echo
        before, interrupt, _ = part.partition("\x03")
        if interrupt and before:
            os.write(fd, before.encode())
            wait_for(before.encode())
            part = interrupt
        os.write(fd, part.encode())
    try:
        while os.read(fd, 4096):
            pass
    except OSError:
        pass
    os.waitpid(pid, 0)
    with open(log, encoding="utf-8") as f:
        return f.read()


def history():
    """Calls that need no terminal: (call, arguments, result) as texts."""
    import readline
    steps = []
    folder = tempfile.mkdtemp()
    names = {"a": os.path.join(folder, "a"), "b": os.path.join(folder, "b"),
             "none": os.path.join(folder, "none", "x")}

    def step(call, *args):
        real = [names.get(a[1:], a) if isinstance(a, str) and a[:1] == "@"
                else a for a in args]
        try:
            result = getattr(readline, call)(*real)
            result = "None" if result is None else str(result)
        except OSError as e:
            result = "%s: [Errno %d]" % (type(e).__name__, e.errno)
        except ValueError as e:
            result = "ValueError: %s" % e
        steps.append((call, [str(a) for a in args], result))
        if call in ("write_history_file", "append_history_file") and \
                os.path.exists(real[-1]):
            with open(real[-1], encoding="utf-8") as f:
                steps.append(("file", [args[-1]], f.read()))

    step("get_history_length")
    step("get_current_history_length")
    step("get_history_item", 1)
    for text in ("one", "zw\u00f6lf", "three", "", "three", "a\tb"):
        step("add_history", text)
    step("get_current_history_length")
    for i in range(-1, 9):
        step("get_history_item", i)
    step("write_history_file", "@a")
    step("replace_history_item", 1, "zwei")
    step("replace_history_item", 0, "eins")
    step("replace_history_item", 6, "x")
    step("replace_history_item", -1, "x")
    step("remove_history_item", 3)
    step("remove_history_item", 5)
    step("remove_history_item", -2)
    for i in range(1, 6):
        step("get_history_item", i)
    step("set_history_length", 2)
    step("get_history_length")
    step("write_history_file", "@b")
    step("read_history_file", "@a")
    step("get_current_history_length")
    step("append_history_file", 3, "@b")
    step("set_history_length", -1)
    step("append_history_file", 2, "@b")
    step("append_history_file", 0, "@b")
    step("clear_history")
    step("get_current_history_length")
    step("read_history_file", "@b")
    step("get_current_history_length")
    step("read_history_file", "@none")
    step("write_history_file", "@none")
    step("append_history_file", 1, "@none")
    step("read_init_file", "@none")
    step("get_completer")
    step("get_completer_delims")
    step("set_completer_delims", "/ ")
    step("get_completer_delims")
    step("get_begidx")
    step("get_endidx")
    step("insert_text", "k\u00f6")
    step("get_line_buffer")
    step("insert_text", "x")
    step("get_line_buffer")
    return steps


def main():
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    sys.dont_write_bytecode = True
    from pascal_literals import pas
    import readline
    if "GNU" not in readline.__doc__:
        raise SystemExit("this Python has no GNU readline")
    print("{ Generated by src/readline_goldens.py from CPython %s with"
          % sys.version.split()[0])
    print("  readline %x.%x; do not edit. }" % divmod(
        readline._READLINE_RUNTIME_VERSION, 256))
    print("const")
    steps = history()
    print("  HISTORY_STEPS: array[0..%d] of record" % (len(steps) - 1))
    print("    Call, Arg1, Arg2, Expected: string;")
    print("  end = (")
    for i, (call, args, result) in enumerate(steps):
        args = args + [""] * (2 - len(args))
        print("    (Call: %s; Arg1: %s;\n      Arg2: %s;\n      Expected: %s)%s"
              % (pas(call), pas(args[0]), pas(args[1]), pas(result),
                 "," if i < len(steps) - 1 else ""))
    print("  );")
    print("  { the mode, the keys for each prompt after #30, and the log }")
    print("  SCENES: array[0..%d] of record" % (len(SCENES) - 1))
    print("    Mode, Keys, Log: string;")
    print("  end = (")
    for i, (mode, keys) in enumerate(SCENES):
        log = run(sys.executable, mode, keys)
        if run(sys.executable, mode, keys) != log:
            raise SystemExit("scene %d differs from run to run" % i)
        print("    (Mode: %s;\n      Keys: %s;\n      Log: %s)%s"
              % (pas(mode), pas("\x1e".join(keys)), pas(log),
                 "," if i < len(SCENES) - 1 else ""))
    print("  );")


if __name__ == "__main__":
    main()
