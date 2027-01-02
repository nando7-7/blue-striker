extends Node3D
## Keep the imported static scenery inexpensive on mobile GPUs.


func _ready() -> void:
	for node in find_children("*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
