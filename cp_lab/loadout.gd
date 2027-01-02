extends Node3D
var catalog=[]
var weapons=[]
var arrows=[]
var rings=[]
var beam
var top=true
var selected=0
func piece(owner_node,mesh,color):
	var n=MeshInstance3D.new()
	n.mesh=mesh
	var mat=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	n.material_override=mat
	owner_node.add_child(n)
	return n
func rod(size,color):
	var m=BoxMesh.new()
	m.size=size
	return piece(self,m,color)
func point(v):
	return Vector3(v[0],v[1],v[2])
func setup(hero):
	catalog=JSON.parse_string(FileAccess.get_file_as_string("res://cp_lab/gear.json"))
	for item in catalog:
		var pivot=Node3D.new()
		hero.add_child(pivot)
		weapons.append(pivot)
		pivot.position=Vector3(0.44,1,-0.22)
		for component in item.parts:
			var mesh=ImmediateMesh.new()
			mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			for face in component[2]:
				for j in range(1,face.size()-1):
					for k in [0,j,j+1]: mesh.surface_add_vertex(point(component[1][int(face[k])]))
			mesh.surface_end()
			piece(pivot,mesh,component[0])
	for i in 6: arrows.append(rod(Vector3(0.09,0.09,0.95),"ffe68a"))
	beam=rod(Vector3(0.11,0.11,1),"87e8ff")
	for i in 3:
		var m=TorusMesh.new()
		m.inner_radius=0.94
		m.outer_radius=1
		rings.append(piece(self,m,"96ddff" if i==0 else "e3a7ff"))
func sync(r):
	for i in weapons.size(): weapons[i].visible=i==selected
	var weapon=weapons[selected]
	weapon.rotation.x=[-1.15,-1.08,-1.2,-0.38,-0.32,-0.32,-1.10][selected]+minf(r.cast,0.85)
	weapon.rotation.y=0.22 if selected<2 else 0.0
	for i in arrows.size():
		arrows[i].visible=i<r.shots.size()
		if arrows[i].visible:
			var a=r.shots[i]
			arrows[i].position=a.p+Vector3.UP
			arrows[i].rotation.y=atan2(-a.dir.x,-a.dir.z)
	beam.visible=r.beam>0
	if beam.visible:
		var d=r.endpoint-r.pos
		beam.position=(r.pos+r.endpoint)*0.5+Vector3.UP
		beam.scale.z=d.length()
		beam.rotation.y=atan2(-d.x,-d.z)
	rings[0].visible=r.role()==1 and r.aim>=0 and r.heavy
	rings[0].position=r.mark+Vector3.UP*0.08
	rings[0].scale=Vector3.ONE*2.9
	for i in 2:
		rings[i+1].visible=i<r.zones.size()
		if rings[i+1].visible:
			rings[i+1].position=r.zones[i][0]+Vector3.UP*0.1
			rings[i+1].scale=Vector3.ONE*r.zones[i][1]
