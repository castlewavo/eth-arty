import socket

sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
sock.bind(("192.168.10.1", 12345))
sock.settimeout(2)

for size in [1, 5, 64, 512, 1024, 1472]:
    data = bytes(i % 256 for i in range(size))

    sock.sendto(data, ("192.168.10.2", 5000))
    reply, addr = sock.recvfrom(2048)

    assert addr == ("192.168.10.2", 5000)
    assert reply == data

    print(f"PASS: {size} bytes")

sock.close()
