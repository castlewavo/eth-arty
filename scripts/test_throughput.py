import socket
import time
import threading

IFACE = "enp4s0f4u1u1"
N = 10000

FPGA_MAC = bytes.fromhex("020000000001")

with open(f"/sys/class/net/{IFACE}/address") as f:
    HOST_MAC = bytes.fromhex(f.read().strip().replace(":", ""))

ETHERTYPE = bytes.fromhex("88b5")

tx = socket.socket(socket.AF_PACKET, socket.SOCK_RAW)
tx.bind((IFACE, 0))

rx = socket.socket(socket.AF_PACKET, socket.SOCK_RAW,socket.htons(0x88B5))
rx.bind((IFACE, 0x88B5))
rx.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 4*1024*1024)
rx.settimeout(0.1)

received = set()
last_rx = 0
stop = threading.Event()

def receiver():
    global last_rx
    while not stop.is_set():
        try:
            frame = rx.recv(2048)
        except socket.timeout:
            continue
        if (len(frame) == 1514 and frame[:14] == HOST_MAC + FPGA_MAC + ETHERTYPE):
            seq = int.from_bytes(frame[14:18], "big")
            if seq < N:
                received.add(seq)
                last_rx = time.perf_counter()

thread = threading.Thread(target=receiver)
thread.start()

start = time.perf_counter()
for i in range(N):
    payload = i.to_bytes(4, "big") + bytes(1496)
    tx.send(FPGA_MAC + HOST_MAC + ETHERTYPE + payload)

send_end = time.perf_counter()
time.sleep(2)

stop.set()
thread.join()

elapsed = max(send_end, last_rx) - start
count = len(received)

print(f"Sent:       {N}")
print(f"Received:   {count}")
print(f"Loss:       {100*(N-count)/N:.2f}%")
print(f"Throughput: {count*1500*8/elapsed/1e6:.2f} Mbps")
print(f"Frame rate: {count/elapsed:.2f} frames/s")

tx.close()
rx.close()

