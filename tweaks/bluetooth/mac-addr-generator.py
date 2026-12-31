import secrets

address = bytearray(secrets.token_bytes(6))
address[0] = (address[0] & 0xFC) | 0x02  # Locally administered, unicast
print(":".join(f"{octet:02X}" for octet in address))
