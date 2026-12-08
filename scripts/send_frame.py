import socket

interface = "enp4s0f4u1u1"

with open(f"/sys/class/net/{interface}/address") as f: src = bytes.fromhex(f.read().strip().replace(":", ""))

dst = bytes.fromhex("020000000001")
ethertype = bytes.fromhex("88b5")
payload = b"HELLO FPGA".ljust(46, b"\x00")

frame = dst + src + ethertype + payload

sock = socket.socket(socket.AF_PACKET, socket.SOCK_RAW)
sock.bind((interface, 0))

sock.send(frame)
sock.close()

print("Frame sent:", frame.hex(" "))
