extends "res://rivals/tailor.gd"
## Turned brass cup. All dimensions are local to the middle of the grips.
## Each finish is a single surface, including both swept handles.
func craft() -> Node3D:
	var cup := Node3D.new()
	cup.name = "Trophy"
	_turn([[-0.122,0],[-0.122,0.106],[-0.116,0.111],[-0.103,0.111],
		[-0.094,0.104],[-0.084,0.102],[-0.081,0.099],[-0.07,0.098],[-0.07,0]])
	_finish(cup, "Plinth", Color("1c2429"), 0.36, 0.37, 0.02)
	_turn([[-0.071,0],[-0.071,0.100],[-0.066,0.101],[-0.061,0.100],
		[-0.053,0.088],[-0.048,0.083],[-0.043,0.062],[-0.033,0.056],
		[-0.032,0.036],[-0.024,0.031],[0.016,0.030],[0.025,0.044],
		[0.036,0.057],[0.043,0.076],[0.057,0.092],[0.067,0.102],
		[0.089,0.126],[0.124,0.148],[0.159,0.163],[0.203,0.172],
		[0.218,0.175],[0.231,0.182],[0.237,0.182],[0.239,0.173],
		[0.217,0.163],[0.180,0.157],[0.139,0.146],[0.110,0.131],
		[0.073,0.090],[0.068,0]])
	for side in [-1.0, 1.0]:
		var path := [Vector2(0.157,0.183),Vector2(0.194,0.198),Vector2(0.232,0.211),
			Vector2(0.264,0.207),Vector2(0.277,0.191),Vector2(0.28,0.168),
			Vector2(0.271,0.145),Vector2(0.228,0.088),Vector2(0.213,0.060),
			Vector2(0.213,-0.047),Vector2(0.201,-0.065),Vector2(0.184,-0.064),
			Vector2(0.161,-0.048),Vector2(0.127,-0.011),Vector2(0.075,0.029)]
		var last := Vector3.ZERO
		for i in path.size():
			var pt := Vector3(path[i].x*side, path[i].y, 0.0)
			if i>0:
				_pipe(last, pt, 0.013, 0, 0.27, false)
			_oval(pt, Vector3.ONE * 0.0131, 0, 0.27, true)
			last = pt
	_finish(cup, "Bowl", Color("ef9c23"), 0.76, 0.235, 0.23)
	_turn([[-0.109,0.111],[-0.108,0.113],[-0.102,0.113],[-0.101,0.111]])
	_turn([[-0.036,0.050],[-0.031,0.059],[-0.023,0.057],[-0.021,0.033]])
	_turn([[0.022,0.036],[0.026,0.054],[0.033,0.059],[0.035,0.054]])
	_turn([[0.070,0.100],[0.078,0.121],[0.084,0.123],[0.087,0.118]])
	_turn([[0.198,0.170],[0.208,0.178],[0.214,0.176],[0.216,0.172]])
	_turn([[0.228,0.176],[0.232,0.186],[0.241,0.186],[0.245,0.182],[0.244,0.168],[0.233,0.166]])
	for i in 24:
		var a := i * TAU / 24.0
		var radial := Vector3(sin(a), 0.0, cos(a))
		_pipe(radial * 0.129 + Vector3.UP * 0.096,
				radial * 0.166 + Vector3.UP * 0.175, 0.004, 0)
	_finish(cup, "Trim", Color("ffe895"), 0.68, 0.18, 0.36)
	return cup

func _turn(profile: Array) -> void:
	var rows := []
	for p: Array in profile:
		rows.append([p[0], p[1], p[1], 0.0])
	_loft(rows, 0, 0.24, 48)

func _finish(root: Node3D, label: String, tint: Color, metallic: float, roughness: float, energy: float) -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.metallic = metallic
	material.roughness = roughness
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = energy
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var obj := MeshInstance3D.new()
	obj.name = label
	obj.mesh = _commit()
	obj.lod_bias = 20.0
	obj.material_override = material
	root.add_child(obj)
