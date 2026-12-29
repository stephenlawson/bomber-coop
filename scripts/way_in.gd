class_name WayIn
extends Node
## How friends reach the host. Asks the host's router to let them in, the same
## way most games do (UPnP), and collects the addresses to give them.

signal done(note: String)

const LEASE := 43200           # seconds. If the game crashes, the router closes the way in by itself
const NAME := "Bomber Co-op"
const VPN_WORDS := ["vpn", "wireguard", "nordlynx", "mullvad", "warp"]

## The address for friends on the internet, once the router has let them in.
var outside := ""
## Why friends on the internet cannot get in, or nothing.
var trouble := ""
var busy := false

var _port := 0
var _thread: Thread
var _router: UPNP              # kept while the way in is open


func open(port: int) -> void:
	_port = port
	busy = true
	# Godot complains if a thread is the first to use these.
	UPNP.new().get_device_count()
	UPNPDevice.new().is_valid_gateway()
	_thread = Thread.new()
	_thread.start(_ask.bind(port, home_addresses()))


func _ask(port: int, homes: Array[String]) -> void:
	var found := {"router": null, "outside": "", "trouble": "router"}
	for home in homes:
		var upnp := UPNP.new()
		upnp.discover_multicast_if = home      # or a VPN swallows the question
		if upnp.discover(2000, 2, "InternetGatewayDevice") != UPNP.UPNP_RESULT_SUCCESS:
			continue
		var state := _gateway(upnp)
		if state == UPNPDevice.IGD_STATUS_DISCONNECTED:      # it has no address of its own on the internet
			found.trouble = "shared"
		if state != UPNPDevice.IGD_STATUS_OK:
			continue
		# Some routers only take a way in without an end date.
		var opened := upnp.add_port_mapping(port, port, NAME, "UDP", LEASE)
		if opened != UPNP.UPNP_RESULT_SUCCESS:
			opened = upnp.add_port_mapping(port, port, NAME, "UDP", 0)
		if opened != UPNP.UPNP_RESULT_SUCCESS:
			found.trouble = "refused"
			continue
		found.router = upnp
		found.outside = upnp.query_external_address()
		found.trouble = "" if is_public(found.outside) else "shared"
		break
	_answered.call_deferred(found)


## The best router among those that answered.
static func _gateway(upnp: UPNP) -> int:
	var best := UPNPDevice.IGD_STATUS_UNKNOWN_ERROR as int
	for i in upnp.get_device_count():
		var state := upnp.get_device(i).igd_status as int
		if state == UPNPDevice.IGD_STATUS_OK:
			return state
		if state == UPNPDevice.IGD_STATUS_DISCONNECTED:
			best = state
	return best


func _answered(found: Dictionary) -> void:
	_thread.wait_to_finish()
	_thread = null
	_router = found.router
	busy = false
	outside = found.outside if found.trouble == "" else ""
	match found.trouble:
		"router":
			trouble = "Your router did not answer. Turn on UPnP in its settings, or forward\n     UDP port %d to this PC. Then friends use the address that a \"what is my IP\" site shows you." % _port
		"refused":
			trouble = "Your router said no. Another PC may already use port %d.\n     You can also forward UDP port %d to this PC. Then friends use the address that a \"what is my IP\" site shows you." % [_port, _port]
		"shared":
			trouble = "Your internet provider shares one address among many homes.\n     Use Tailscale instead."
	if vpn() != "":
		trouble = "%s is on, and friends cannot get in through it.\n     Turn it off while you host, or use Tailscale." % vpn()
	done.emit("Friends can join. Press C for the address to send them" if trouble == "" else "Friends on the internet cannot get in yet. Press C to see why")


func close() -> void:
	if _thread:
		_thread.wait_to_finish()
		_thread = null
		busy = false
	if _router:
		_router.delete_port_mapping(_port, "UDP")
		_router = null
	outside = ""
	trouble = ""


func _exit_tree() -> void:
	close()


## What to tell friends, for the crew list.
func lines() -> String:
	var out := "FRIENDS CAN JOIN AT\n"
	if busy:
		out += "     Over the internet:  asking your router...\n"
	elif outside != "":
		out += "     Over the internet:  %s\n" % outside
	if trouble != "":
		out += "     Not over the internet yet. %s\n" % trouble
	if tailscale() != "":
		out += "     With Tailscale:  %s\n" % tailscale()
	for home in home_addresses():
		out += "     On your network:  %s\n" % home
	return out


## This PC's addresses on real networks at home, not those of VPNs or virtual machines.
static func home_addresses() -> Array[String]:
	var out: Array[String] = []
	for card: Dictionary in IP.get_local_interfaces():
		var title := str(card.friendly).to_lower()
		if _is_vpn(title) or title.contains("tailscale") or title.contains("vethernet") or title.contains("virtual"):
			continue
		for address: String in card.addresses:
			var p := _parts(address)
			if p.size() == 4 and (p[0] == 10 or (p[0] == 192 and p[1] == 168) or (p[0] == 172 and p[1] >= 16 and p[1] < 32)):
				out.append(address)
	return out


static func tailscale() -> String:
	for address: String in IP.get_local_addresses():
		var p := _parts(address)
		if p.size() == 4 and p[0] == 100 and p[1] >= 64 and p[1] < 128:
			return address
	return ""


## The name of a VPN that is on, or nothing. Tailscale does not get in the way.
static func vpn() -> String:
	for card: Dictionary in IP.get_local_interfaces():
		if _is_vpn(str(card.friendly).to_lower()):
			for address: String in card.addresses:
				if _parts(address).size() == 4 and not address.begins_with("169.254."):
					return card.friendly
	return ""


static func _is_vpn(title: String) -> bool:
	for word: String in VPN_WORDS:
		if title.contains(word):
			return true
	return false


static func is_public(address: String) -> bool:
	var p := _parts(address)
	if p.size() != 4 or p[0] in [0, 10, 127]:
		return false
	return not (p[0] == 192 and p[1] == 168 or p[0] == 172 and p[1] >= 16 and p[1] < 32 \
		or p[0] == 100 and p[1] >= 64 and p[1] < 128 or p[0] == 169 and p[1] == 254)


static func _parts(address: String) -> Array[int]:
	var out: Array[int] = []
	if address.count(".") == 3 and not address.contains(":"):
		for part in address.split("."):
			out.append(int(part))
	return out
