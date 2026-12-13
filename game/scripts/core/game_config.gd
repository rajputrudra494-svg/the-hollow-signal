extends Node
## Global constants. Change PROTOCOL_VERSION whenever an RPC signature,
## replicated property or world-state key format changes: clients with a
## different protocol are refused at admission instead of desyncing.

const GAME_VERSION := "0.1.0-netproto"
const PROTOCOL_VERSION := 1

## Total players including the host. The design supports exactly 1–6.
const MAX_PLAYERS := 6
const MIN_PLAYERS := 1

## Default UDP port. Chosen from the unassigned range; any port works.
const DEFAULT_PORT := 24650

## How long a disconnected player's seat (position, slot, items) is kept.
const RESERVATION_SECONDS := 300.0

## Authentication / level-load window for joining clients (slow disks!).
const AUTH_TIMEOUT := 45.0

## Max distance (m) between a player and an object for the host to accept
## an interaction. Slightly generous to absorb latency.
const INTERACT_VALIDATE_DISTANCE := 3.75

const PROTOTYPE_LEVEL := "res://scenes/levels/proto_main_street.tscn"
const MAIN_MENU := "res://scenes/boot/main.tscn"
const CALIBRATION := "res://scenes/ui/brightness_calibration.tscn"
const LOOKDEV_CORNER := "res://scenes/lookdev/beauty_corner.tscn"

## Investigator slots. Cosmetic + dialogue only: no slot has abilities the
## others lack, so a solo player never misses gameplay.
const SLOT_COLORS: Array[Color] = [
	Color(0.80, 0.70, 0.50), Color(0.45, 0.62, 0.78), Color(0.70, 0.45, 0.45),
	Color(0.50, 0.72, 0.55), Color(0.70, 0.60, 0.80), Color(0.82, 0.62, 0.38),
]
