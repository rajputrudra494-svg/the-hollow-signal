class_name RoomCode
extends RefCounted
## Turns "address:port" into a short shareable code and back, with no server.
##
## IPv4 + port  -> 10 characters  (e.g. "K3J9Q-X2AMV")
## IPv6 + port  -> 29 characters
##
## The bytes are XOR-masked so the code does not visibly contain the IP.
## This is OBFUSCATION, not security: anyone with the code can decode the
## address. It exists so hosts can share/stream a code without showing their
## IP in plain text. Use the optional session password for access control.

const ALPHABET := "0123456789ABCDEFGHJKMNPQRSTVWXYZ" # Crockford base32
const MASK := [0x5A, 0xC3, 0x17, 0x9E, 0x6B, 0x2D, 0xF0, 0x84, 0x39]


static func encode(address: String, port: int) -> String:
	var bytes := PackedByteArray()
	if address.is_valid_ip_address() and not address.contains(":"):
		for part in address.split("."):
			bytes.append(int(part))
	elif address.is_valid_ip_address():
		bytes = _ipv6_to_bytes(address)
		if bytes.is_empty():
			return ""
	else:
		return ""
	bytes.append((port >> 8) & 0xFF)
	bytes.append(port & 0xFF)
	for i in bytes.size():
		bytes[i] = bytes[i] ^ MASK[i % MASK.size()]
	var code := _to_base32(bytes)
	return _group(code)


## Returns {"address": String, "port": int} or {} if the text is not a code.
static func decode(text: String) -> Dictionary:
	var clean := text.to_upper().replace("-", "").replace(" ", "")
	clean = clean.replace("O", "0").replace("I", "1").replace("L", "1")
	var nbytes := 0
	if clean.length() == 10:
		nbytes = 6
	elif clean.length() == 29:
		nbytes = 18
	else:
		return {}
	for c in clean:
		if not ALPHABET.contains(c):
			return {}
	var bytes := _from_base32(clean, nbytes)
	for i in bytes.size():
		bytes[i] = bytes[i] ^ MASK[i % MASK.size()]
	var port := (bytes[nbytes - 2] << 8) | bytes[nbytes - 1]
	var address := ""
	if nbytes == 6:
		address = "%d.%d.%d.%d" % [bytes[0], bytes[1], bytes[2], bytes[3]]
	else:
		var groups: PackedStringArray = []
		for i in range(0, 16, 2):
			groups.append("%x" % ((bytes[i] << 8) | bytes[i + 1]))
		address = ":".join(groups)
	return {"address": address, "port": port}


static func _to_base32(bytes: PackedByteArray) -> String:
	var out := ""
	var buffer := 0
	var bits := 0
	for b in bytes:
		buffer = ((buffer << 8) | b) & 0xFFFF
		bits += 8
		while bits >= 5:
			bits -= 5
			out += ALPHABET[(buffer >> bits) & 31]
	if bits > 0:
		out += ALPHABET[(buffer << (5 - bits)) & 31]
	return out


static func _from_base32(text: String, nbytes: int) -> PackedByteArray:
	var out := PackedByteArray()
	var buffer := 0
	var bits := 0
	for c in text:
		buffer = ((buffer << 5) | ALPHABET.find(c)) & 0xFFFF
		bits += 5
		if bits >= 8:
			bits -= 8
			if out.size() < nbytes:
				out.append((buffer >> bits) & 0xFF)
	return out


static func _group(code: String) -> String:
	var parts: PackedStringArray = []
	for i in range(0, code.length(), 5):
		parts.append(code.substr(i, 5))
	return "-".join(parts)


static func _ipv6_to_bytes(address: String) -> PackedByteArray:
	var addr := address.split("%")[0] # drop zone id
	var halves := addr.split("::")
	if halves.size() > 2:
		return PackedByteArray()
	var head: PackedStringArray = halves[0].split(":", false)
	var tail: PackedStringArray = halves[1].split(":", false) if halves.size() == 2 else PackedStringArray()
	var missing := 8 - head.size() - tail.size()
	if missing < 0 or (halves.size() == 1 and missing != 0):
		return PackedByteArray()
	var groups: PackedStringArray = head
	for i in missing:
		groups.append("0")
	groups.append_array(tail)
	var out := PackedByteArray()
	for g in groups:
		var v := g.hex_to_int()
		out.append((v >> 8) & 0xFF)
		out.append(v & 0xFF)
	return out
