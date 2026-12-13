"""Write the VS-0 Godot master-material instances (.tres) from one table.

Blender material names (M_*) map 1:1 to these files; the import script
res://scripts/editor/vesper_import.gd swaps them in when a .glb is imported.

Usage: python -I tools/make_vs0_materials.py
Output: game/materials/vs0/M_*.tres
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "game", "materials", "vs0")
TEX = "res://assets/textures/vs0"

# name: (texture set, {shader params})
SURFACES = {
    "M_brick":         ("brick",          {"grime_strength": 0.45}),
    "M_concrete":      ("concrete",       {}),
    "M_trim_stone":    ("concrete",       {"albedo_mul": (1.18, 1.14, 1.05), "macro_variation": 0.15}),
    "M_kerb":          ("concrete",       {"albedo_mul": (0.95, 0.95, 0.93), "grime_height": 0.25}),
    "M_pavement":      ("pavement",       {"albedo_mul": (0.8, 0.8, 0.8), "puddle_amount": 0.35, "puddle_level": 0.3, "grime_strength": 0.0}),
    "M_asphalt":       ("asphalt",        {"tile_m": (4.0, 4.0), "albedo_mul": (1.35, 1.35, 1.35), "puddle_amount": 0.9, "puddle_level": 0.52, "grime_strength": 0.0, "macro_variation": 0.4}),
    "M_road_paint":    ("plaster",        {"tint": (0.85, 0.78, 0.5), "albedo_mul": (0.9, 0.9, 0.9), "macro_variation": 0.6, "puddle_amount": 0.3}),
    "M_clapboard":     ("clapboard",      {"tint": (0.47, 0.6, 0.57)}),
    "M_trim_cream":    ("plaster",        {"tint": (0.86, 0.82, 0.7), "roughness_scale": 0.75, "tile_m": (0.6, 0.6)}),
    "M_frame_teal":    ("painted_metal",  {"tint": (0.14, 0.27, 0.25), "tile_m": (0.5, 0.5)}),
    "M_shop_paint":    ("painted_metal",  {"tint": (0.2, 0.39, 0.37), "tile_m": (0.7, 0.7)}),
    "M_fascia":        ("painted_metal",  {"tint": (0.06, 0.13, 0.13), "tile_m": (1.2, 1.2)}),
    "M_door_oxblood":  ("painted_metal",  {"tint": (0.36, 0.08, 0.07), "tile_m": (0.8, 0.8)}),
    "M_metal_grey":    ("painted_metal",  {"tint": (0.38, 0.4, 0.4), "tile_m": (0.6, 0.6)}),
    "M_metal_livery":  ("painted_metal",  {"tint": (0.3, 0.52, 0.5), "tile_m": (0.6, 0.6)}),
    "M_metal_horn":    ("painted_metal",  {"tint": (0.66, 0.65, 0.58), "tile_m": (0.4, 0.4)}),
    "M_insulator":     ("painted_metal",  {"tint": (0.5, 0.68, 0.6), "roughness_scale": 0.5, "tile_m": (0.2, 0.2)}),
    "M_wood":          ("wood_weathered", {"tile_m": (0.8, 1.6)}),
    "M_plywood":       ("wood_weathered", {"albedo_mul": (1.25, 1.12, 0.92), "tile_m": (1.2, 1.2)}),
    "M_canvas":        ("plaster",        {"tint": (0.13, 0.23, 0.17), "tile_m": (0.5, 0.5)}),
    "M_plaster":       ("plaster",        {"tint": (0.72, 0.64, 0.5), "wet_response": 0.0, "grime_strength": 0.15}),
    "M_plaster_dark":  ("plaster",        {"tint": (0.22, 0.21, 0.2), "wet_response": 0.0, "grime_strength": 0.0}),
    "M_floor_wood":    ("wood_weathered", {"albedo_mul": (0.8, 0.7, 0.58), "wet_response": 0.0, "tile_m": (0.6, 1.2), "grime_strength": 0.0}),
    "M_shingles":      ("shingles",       {"grime_strength": 0.0}),
}


def fmt(v):
    if isinstance(v, tuple) and len(v) == 2:
        return f"Vector2({v[0]}, {v[1]})"
    if isinstance(v, tuple):
        return f"Vector3({v[0]}, {v[1]}, {v[2]})"
    return str(v)


def surface(name, tex, params):
    lines = [
        '[gd_resource type="ShaderMaterial" load_steps=5 format=3]', "",
        '[ext_resource type="Shader" path="res://shaders/vesper_surface.gdshader" id="1"]',
        f'[ext_resource type="Texture2D" path="{TEX}/{tex}_albedo.png" id="2"]',
        f'[ext_resource type="Texture2D" path="{TEX}/{tex}_normal.png" id="3"]',
        f'[ext_resource type="Texture2D" path="{TEX}/{tex}_mask.png" id="4"]', "",
        "[resource]", f'resource_name = "{name}"', 'shader = ExtResource("1")',
        'shader_parameter/albedo_tex = ExtResource("2")',
        'shader_parameter/normal_tex = ExtResource("3")',
        'shader_parameter/mask_tex = ExtResource("4")',
    ]
    for k, v in params.items():
        lines.append(f"shader_parameter/{k} = {fmt(v)}")
    return "\n".join(lines) + "\n"


SPECIAL = {
    "M_glass": """[gd_resource type="ShaderMaterial" load_steps=3 format=3]

[ext_resource type="Shader" path="res://shaders/vesper_glass.gdshader" id="1"]
[ext_resource type="Texture2D" path="res://assets/textures/vs0/glass_grime.png" id="2"]

[resource]
resource_name = "M_glass"
render_priority = 0
shader = ExtResource("1")
shader_parameter/grime_tex = ExtResource("2")
""",
    # Sodium lamp bowl: warm, bright; WorldLight-style scripts drive its energy.
    "M_lamp_glass": """[gd_resource type="StandardMaterial3D" format=3]

[resource]
resource_name = "M_lamp_glass"
albedo_color = Color(1, 0.72, 0.42, 1)
roughness = 0.35
emission_enabled = true
emission = Color(1, 0.55, 0.2, 1)
emission_energy_multiplier = 9.0
""",
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, (tex, params) in SURFACES.items():
        with open(os.path.join(OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write(surface(name, tex, params))
    for name, body in SPECIAL.items():
        with open(os.path.join(OUT, name + ".tres"), "w", encoding="utf-8", newline="\n") as f:
            f.write(body)
    print(f"wrote {len(SURFACES) + len(SPECIAL)} materials to {OUT}")


if __name__ == "__main__":
    main()
