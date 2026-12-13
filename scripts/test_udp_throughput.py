import socket
import time

FPGA_IP = "192.168.10.2"
HOST_IP = "192.168.10.1"
PORT = 5000

NUM_PACKETS = 10000
PAYLOAD_SIZE = 1472

sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
sock.bind((HOST_IP, 12345))
sock.settimeout(0.1)
received = 0
lost = 0

start = time.perf_counter()
for i in range(NUM_PACKETS):
    data = i.to_bytes(4, "big") + bytes(PAYLOAD_SIZE - 4)
    sock.sendto(data, (FPGA_IP, PORT))
    try:
        reply, addr = sock.recvfrom(2048)
        if reply == data and addr == (FPGA_IP, PORT):
            received += 1
        else:
            lost += 1
    except socket.timeout:
        lost += 1
elapsed = time.perf_counter() - start
throughput = received * PAYLOAD_SIZE * 8 / elapsed / 1e6

print(f"Sent:        {NUM_PACKETS}")
print(f"Received:    {received}")
print(f"Loss:        {100 * lost / NUM_PACKETS:.2f}%")
print(f"Duration:    {elapsed:.3f} s")
print(f"Throughput:  {throughput:.2f} Mbps")
print(f"Packet rate: {received / elapsed:.2f} packets/s")

sock.close()
