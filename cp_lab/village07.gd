extends Node3D
var blocks=[]
var rng=RandomNumberGenerator.new()
func vertex(v):
	return Vector3(v[0],v[1],v[2])
func build(parts):
	var mesh=ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in parts:
		for i in p[1].size():
			var tri=p[1][i]
			var a=vertex(p[0][int(tri[0])])
			var b=vertex(p[0][int(tri[1])])
			var c=vertex(p[0][int(tri[2])])
			mesh.surface_set_normal((b-a).cross(c-a).normalized())
			mesh.surface_set_color(Color(p[2][i]))
			for pt in [a,c,b]: mesh.surface_add_vertex(pt)
	mesh.surface_end()
	var mat=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.surface_set_material(0,mat)
	return mesh
func setup(lab):
	rng.seed=1537
	var source=JSON.parse_string(FileAccess.get_file_as_string("res://cp_lab/vila07.json"))
	var assets=source.map(build)
	for n in lab.get_children():
		if n is MeshInstance3D and n.mesh is BoxMesh and n!=lab.post and n.position.z!=-32: n.hide()
		if n is DirectionalLight3D:
			n.shadow_enabled=true
			n.directional_shadow_max_distance=45
			n.light_color=Color("ffe6c3")
			n.light_energy=0.55
	lab.cam.environment.background_color=Color("b1c7cc")
	lab.cam.environment.ambient_light_color=Color("dfe9ff")
	lab.cam.environment.ambient_light_energy=0.55
	lab.part(self,Vector3(0,-0.18,-14),Vector3(165,0.28,165),"616f4c")
	lab.part(self,Vector3(0,-0.12,-15),Vector3(11,0.2,64),"827966")
	for side in [-1,1]:
		for j in 65:
			var z=14-j
			lab.part(self,Vector3(side*5.48,0.005,z),Vector3(0.42,0.12,0.96),["908875","aca38e","958b73"][rng.randi_range(0,2)])
			for lane in [1.06,4.93]:
				lab.part(self,Vector3(side*lane,-0.018,z),Vector3(rng.randf_range(0.16,0.32),0.015,0.995),"6f6656")
			for k in 3:
				var rock=lab.part(self,Vector3(side*rng.randf_range(5.88,8.8),0,z+rng.randf()),Vector3(0.22,0.16,0.32)*rng.randf_range(0.5,2.0),["53643e","90905c","827968"][k])
				rock.rotation.y=rng.randf()*PI
			for k in 2:
				lab.part(self,Vector3(side*rng.randf_range(0.15,4.7),-0.012,z+rng.randf()),Vector3(rng.randf_range(0.06,0.36),0.01,0.09),"958a73").rotation.y=rng.randf()
		for j in 8:
			var z=13.0-j*8.5+side*1.5
			place(assets[(j+int(side>0))%2],Vector3(side*8.5,0,z),side*PI/2,0.86)
			place(assets[2+j%2],Vector3(side*7.65,0,z-4.4),0,0.76)
			place(assets[3],Vector3(side*13.3,0,z-3),0,1.2)
		for z in [9,-40]:
			place(assets[2],Vector3(side*4,0,z),0,1.15)
			place(assets[3],Vector3(side*1.8,0,z+sign(z)*3),0,1.4)
func place(mesh,p,angle,factor):
	var n=MeshInstance3D.new()
	n.mesh=mesh
	n.position=p
	n.rotation.y=angle
	n.scale=Vector3.ONE*factor
	add_child(n)
	blocks.append(n)
func clear_sight(camera,subjects):
	for n in blocks:
		var b=n.global_transform*n.get_aabb()
		n.visible=true
		for p in subjects:
			if b.grow(0.3).intersects_segment(camera,p+Vector3.UP)!=null:
				n.visible=false
				break
