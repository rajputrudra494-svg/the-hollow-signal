class_name EnvironmentProfile
extends Node
## Applies the player's quality preset and brightness calibration to a level's
## WorldEnvironment, sun and viewport. Purely local presentation: never
## networked, so players in one session can use different presets.
##
## Presets (measured on Intel UHD, docs/visual/TECHNICAL_REQUIREMENTS.md 2-3):
##   Low:    FSR 1.0 @ 72 %, no SSAO/SSR/SSIL/volumetric fog, sun shadows off
##   Medium: FSR 1.0 @ 85 %, SSAO, volumetric fog, sun shadows
##   High:   native, + SSR and SSIL
## Nodes in the "quality_listeners" group get apply_quality(preset).

@export var world_environment: WorldEnvironment
@export var sun: DirectionalLight3D
## Exposure the level is lit for; the player's brightness multiplies it.
@export var base_exposure: float = 1.0
## Volumetric fog density used on Medium/High (Low uses depth fog + fog cards).
@export var volumetric_density: float = 0.018
## Whether this profile may change the viewport's scaling (menus say no).
@export var control_viewport: bool = true


func _ready() -> void:
	if world_environment == null:
		world_environment = _find_world_environment(get_parent())
	Settings.changed.connect(apply)
	apply.call_deferred()


func _exit_tree() -> void:
	if control_viewport and is_inside_tree():
		var vp := get_viewport()
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = 1.0


func apply() -> void:
	if not is_inside_tree():
		return
	var q := Settings.effective_quality()
	if world_environment and world_environment.environment:
		var env := world_environment.environment
		env.tonemap_exposure = base_exposure * Settings.brightness
		env.sdfgi_enabled = false                       # measured: +20 ms on UHD
		env.volumetric_fog_enabled = q >= 1
		env.volumetric_fog_density = volumetric_density
		env.ssao_enabled = q >= 1
		env.ssr_enabled = q >= 2
		env.ssil_enabled = q >= 2
		# Bicubic glow upscale is a measurable cost on integrated GPUs.
		RenderingServer.environment_glow_set_use_bicubic_upscale(q >= 1)
	if sun:
		sun.shadow_enabled = q >= 1
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if q == 1 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	if control_viewport:
		var vp := get_viewport()
		match q:
			0:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
				vp.scaling_3d_scale = 0.72
			1:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
				vp.scaling_3d_scale = 0.85
			_:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
				vp.scaling_3d_scale = 1.0
	get_tree().call_group(&"quality_listeners", &"apply_quality", q)


static func _find_world_environment(root: Node) -> WorldEnvironment:
	if root == null:
		return null
	for c in root.get_children():
		if c is WorldEnvironment:
			return c
	return null
