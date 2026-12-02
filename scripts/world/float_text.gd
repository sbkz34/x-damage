extends RefCounted
## Petit texte flottant (dégâts, soins) qui monte et s'efface en une demi-seconde.


static func spawn(parent: Node, at: Vector3, text: String, color: Color, size := 64) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = size
	label.pixel_size = 0.005
	label.outline_size = 14
	label.modulate = color
	label.no_depth_test = true
	label.top_level = true
	label.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	parent.add_child(label)
	label.global_position = at + Vector3(randf_range(-0.2, 0.2), 0.2, 0.0)
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "global_position", label.global_position + Vector3.UP * 0.6, 0.5)
	tween.tween_property(label, "modulate:a", 0.0, 0.5)
	tween.chain().tween_callback(label.queue_free)
