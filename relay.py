# Joins stdin/stdout to Apple's USB service on Windows (127.0.0.1:27015), so WSL can reach it.
import msvcrt, os, socket, threading
for fd in (0, 1): msvcrt.setmode(fd, os.O_BINARY)
s = socket.create_connection(("127.0.0.1", 27015))
def up():
    while d := os.read(0, 65536): s.sendall(d)
    s.shutdown(socket.SHUT_WR)
threading.Thread(target=up, daemon=True).start()
while d := s.recv(65536):
    while d: d = d[os.write(1, d):]
os._exit(0)
