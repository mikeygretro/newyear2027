"""Send one command to a running Amiberry over its IPC socket."""
import socket
import sys

sock = socket.socket(socket.AF_UNIX)
sock.settimeout(10)
sock.connect("/tmp/amiberry.sock")
sock.sendall(("\t".join(sys.argv[1:]) + "\n").encode())
print(sock.recv(4096).decode(errors="replace").strip())
