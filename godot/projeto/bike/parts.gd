extends RefCounted
## Small rigid parts for the dashboard and the B-key block model.

static func paint(color: String, roughness := 0.65, metal := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.roughness = roughness
	material.metallic = metal
	return material

static func piece(parent: Node3D, mesh: Mesh, material: Material, at := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material
	part.position = at
	parent.add_child(part)
	return part

static func block(parent: Node3D, material: Material, at: Vector3, size: Vector3, angle := 0.0) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	var part := piece(parent, shape, material, at)
	part.rotation.x = angle
	return part

static func tube(parent: Node3D, material: Material, a: Vector3, b: Vector3,
		radius: float, tip := -1.0, sides := 8) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.bottom_radius = radius
	shape.top_radius = radius if tip < 0.0 else tip
	shape.height = a.distance_to(b)
	shape.radial_segments = sides
	shape.rings = 0
	var part := piece(parent, shape, material, a.lerp(b, 0.5))
	part.quaternion = Quaternion(Vector3.UP, a.direction_to(b))
	return part

static func bevel(size: Vector3, radius: float) -> ArrayMesh:
	var half := size * 0.5
	var limit := half - Vector3.ONE * radius
	var grid := []
	for d: float in [half.x, half.y, half.z]:
		grid.append([-d, -d + radius * 0.5, -d + radius, d - radius, d - radius * 0.5, d])
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base := 0
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for side in [-1, 1]:
			for y in 6:
				for x in 6:
					var p := Vector3.ZERO
					p[axis] = half[axis] * side
					p[u] = grid[u][x]
					p[v] = grid[v][y]
					var q := p.clamp(-limit, limit)
					var n := (p - q).normalized()
					surface.set_normal(n)
					surface.set_uv(Vector2(x, y) / 5.0)
					surface.add_vertex(q + n * radius)
					if x < 5 and y < 5:
						var i := base + y * 6 + x
						var du := 1 if side > 0 else 6
						var dv := 6 if side > 0 else 1
						for index in [i, i + dv, i + du, i + du, i + dv, i + 7]:
							surface.add_index(index)
			base += 36
	return surface.commit()
