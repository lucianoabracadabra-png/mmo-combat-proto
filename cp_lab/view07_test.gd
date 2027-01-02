extends SceneTree
var errors=0
func test(ok,label):
	if not ok: errors+=1
	print("OK " if ok else "FALHA ",label)
func _init(): call_deferred("go")
func go():
	var s=load("res://cp_lab/classes06.tscn").instantiate()
	root.add_child(s)
	s.set_physics_process(false)
	s.draw_state()
	test(s.village.blocks.size()>20,"vila")
	var e=InputEventMouseButton.new()
	e.position=s.cam.unproject_position(s.r.mob[1]+Vector3.UP)
	e.pressed=true
	e.button_index=MOUSE_BUTTON_LEFT
	s._input(e)
	test(s.r.target==1 and not s.started,"seleção sem ataque")
	e.double_click=true
	s._input(e)
	test(s.started and s.r.auto_hit,"duplo clique")
	e.button_index=MOUSE_BUTTON_WHEEL_UP
	s._input(e)
	test(s.zoom<14.5,"aproximação")
	e.button_index=MOUSE_BUTTON_RIGHT
	s._input(e)
	var motion=InputEventMouseMotion.new()
	motion.relative=Vector2(100,200)
	s._input(motion)
	test(s.pitch==86 and s.yaw<0,"órbita")
	e.pressed=false
	s._input(e)
	test(not s.orbit,"liberar ponteiro")
	var k=InputEventKey.new()
	k.keycode=KEY_L
	k.pressed=true
	s._input(k)
	s._physics_process(0.016)
	test(s.lock_on,"seguir")
	k.keycode=KEY_HOME
	s._input(k)
	test(s.pitch==48 and s.zoom==14.5 and s.yaw==0 and not s.lock_on,"restaurar")
	s.r.hp-=10
	s.draw_state()
	test(s.feedbacks.size()==1,"dano flutuante")
	for pitch in [15,45,86]:
		s.pitch=pitch
		for yaw in 12:
			s.yaw=yaw*PI/6
			s.draw_state()
			if not s.cam.global_transform.is_finite(): errors+=1
	quit(errors)
