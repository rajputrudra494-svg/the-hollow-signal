class_name NetDiagnostics
extends RefCounted
## Connection helpers that need no external server:
##  * lists this PC's LAN / IPv6 addresses
##  * asks the router (UPnP) for its WAN address and classifies the network
##    (public IPv4, double NAT, or carrier-grade NAT where hosting over IPv4
##    is impossible without a relay/VPN)
##  * optionally asks the router to forward the game port (user-initiated)
## UPnP calls block, so they run on a worker thread.

static var external_address := ""
static var last_report := ""
static var _mapped_port := 0
static var _thread: Thread


static func lan_addresses() -> PackedStringArray:
	var out := PackedStringArray()
	for a in IP.get_local_addresses():
		if is_private_ipv4(a) or is_global_ipv6(a):
			out.append(a)
	return out


static func is_private_ipv4(a: String) -> bool:
	if a.contains(":") or not a.is_valid_ip_address():
		return false
	var p := a.split(".")
	var b0 := int(p[0])
	var b1 := int(p[1])
	return b0 == 10 or (b0 == 172 and b1 >= 16 and b1 <= 31) or (b0 == 192 and b1 == 168)


static func is_cgnat_ipv4(a: String) -> bool:
	if a.contains(":") or not a.is_valid_ip_address():
		return false
	var p := a.split(".")
	return int(p[0]) == 100 and int(p[1]) >= 64 and int(p[1]) <= 127


static func is_global_ipv6(a: String) -> bool:
	if not a.contains(":"):
		return false
	var first := a.split(":")[0].hex_to_int()
	return first >= 0x2000 and first <= 0x3fff


## Classifies a WAN address reported by the router.
static func classify(wan: String) -> String:
	if wan == "":
		return "unknown"
	if is_cgnat_ipv4(wan):
		return "cgnat"
	if is_private_ipv4(wan):
		return "double_nat"
	return "public_ipv4"


static func describe(kind: String) -> String:
	match kind:
		"public_ipv4":
			return "Router has a public IPv4 address: hosting works if UDP is forwarded (UPnP or manually)."
		"double_nat":
			return "Router is behind another router (double NAT): forward the port on BOTH, or use IPv6 / a VPN-LAN tool."
		"cgnat":
			return "Your ISP uses carrier-grade NAT: friends cannot reach you over IPv4. Try IPv6, or a VPN-LAN tool (see docs/networking)."
	return "Router did not answer UPnP: enable UPnP, forward the port manually, or use a VPN-LAN tool."


## Read-only: discovers the gateway and its WAN address. Never changes the router.
static func diagnose_async(done: Callable) -> void:
	_run(func() -> void:
		var upnp := UPNP.new()
		var err := upnp.discover(2000, 2, "InternetGatewayDevice")
		var result := {"upnp": err == UPNP.UPNP_RESULT_SUCCESS and upnp.get_gateway() != null and upnp.get_gateway().is_valid_gateway()}
		result["wan"] = upnp.query_external_address() if result.upnp else ""
		result["kind"] = classify(result.wan)
		done.call_deferred(result))


## User-initiated: asks the router to forward UDP <port> to this PC.
static func open_port_async(port: int, done: Callable) -> void:
	_run(func() -> void:
		var upnp := UPNP.new()
		var report := ""
		var err := upnp.discover(2000, 2, "InternetGatewayDevice")
		if err != UPNP.UPNP_RESULT_SUCCESS or upnp.get_gateway() == null or not upnp.get_gateway().is_valid_gateway():
			report = describe("unknown")
		else:
			var wan := upnp.query_external_address()
			var kind := classify(wan)
			var map_err := upnp.add_port_mapping(port, port, "The Hollow Signal", "UDP")
			if map_err == UPNP.UPNP_RESULT_SUCCESS:
				_mapped_port = port
				external_address = wan if kind == "public_ipv4" else ""
				report = "UPnP opened UDP %d. %s" % [port, describe(kind)]
			else:
				report = "Router refused the port mapping (code %d). %s" % [map_err, describe(kind)]
		last_report = report
		done.call_deferred())


## Removes the mapping we created, if any (called when the session ends).
static func close_port() -> void:
	if _mapped_port == 0:
		return
	var port := _mapped_port
	_mapped_port = 0
	external_address = ""
	_run(func() -> void:
		var upnp := UPNP.new()
		if upnp.discover(2000, 2, "InternetGatewayDevice") == UPNP.UPNP_RESULT_SUCCESS:
			upnp.delete_port_mapping(port, "UDP"))


static func _run(job: Callable) -> void:
	if _thread and _thread.is_started():
		_thread.wait_to_finish()
	_thread = Thread.new()
	_thread.start(job)
