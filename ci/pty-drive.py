"""Runs a program in a pseudo-terminal, types what it is told at the times it is told,
and prints what the screen was sent. Ends the program after a time limit, whatever it does.

  ptydrive.py SECONDS 'KEYS@T,KEYS@T,...' -- program args...

Use RESIZE=35x20@T to resize the PTY and mark the boundary in the recording.
KEYS is a Python string literal body (\\x7f, \\r); T is seconds from the start.
PTY_SIZE=COLUMNSxROWS (45x20) in the environment is the size of the terminal; without it
the terminal does not say its size (0 by 0).
"""
import fcntl, os, pty, re, select, signal, struct, sys, termios, time

limit = float(sys.argv[1])
steps = []
for part in sys.argv[2].split(","):
    keys, at = part.rsplit("@", 1)
    steps.append((float(at), keys.encode("utf-8").decode("unicode_escape").encode("latin-1").decode("utf-8", "replace")
                  if "\\" in keys else keys))
argv = sys.argv[sys.argv.index("--") + 1:]
size = os.environ.get("PTY_SIZE", "")

pid, fd = pty.fork()
if pid == 0:
    if size:
        columns, rows = map(int, size.split("x"))
        fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", rows, columns, 0, 0))
    os.execvp(argv[0], argv)
t0 = time.time()
out = b""
steps.sort()
while time.time() - t0 < limit:
    while steps and time.time() - t0 >= steps[0][0]:
        keys = steps.pop(0)[1]
        if re.fullmatch(r"RESIZE=\d+x\d+", keys):
            columns, rows = map(int, keys[7:].split("x"))
            fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", rows, columns, 0, 0))
            out += b"\x00RESIZE\x00"
        else:
            os.write(fd, keys.encode("utf-8"))
    r, _, _ = select.select([fd], [], [], 0.05)
    if r:
        try:
            data = os.read(fd, 65536)
        except OSError:
            break
        if not data:
            break
        out += data
try:
    os.kill(pid, signal.SIGKILL)
except ProcessLookupError:
    pass
sys.stdout.write(out.decode("utf-8", "replace"))
