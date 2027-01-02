extends SceneTree
const Run=preload("res://cp_lab/caravana_03.gd").Expedition
var errors=0
func check(ok,msg):
	if not ok: errors+=1
	print("OK " if ok else "FALHA ",msg)
func _init():
	var r=Run.new()
	r.pos=Vector3.ZERO
	r.mob=[Vector3.FORWARD,Vector3.BACK]
	r.attack(false)
	r.swap()
	r.hit()
	check(r.life==[80,70] and r.target==1,"alvo original")
	r.guard=true
	r.impact(0)
	r.mob[0]=Vector3.BACK
	r.impact(0)
	check(r.hp==81,"frente e costas")
	r=Run.new(1,2)
	r.guard=true
	r.mob[0]=Vector3.FORWARD
	r.impact(0)
	check(r.hp==100,"guarda reforçada")
	for side in [1,-1]:
		for mode in [0,1,2,3,4,5]:
			r=Run.new(side,1 if mode==3 else 0)
			if mode in [2,3,5]: r.swap()
			for frame in 5500:
				if r.stop and r.pos.distance_to(r.cart)<3.5:
					r.interact()
					r.depart(true)
					r.swap()
				var m=r.pos.direction_to(r.cart+Vector3(2*side,0,1))
				if mode>0 and r.life[r.target]>0:
					var d=r.pos.distance_to(r.mob[r.target])
					if d>1.9: m=r.pos.direction_to(r.mob[r.target])
					else: m=Vector3.ZERO
					if d<=2.7: r.attack(r.power>=2)
				if mode>=4 and r.rescue_left>0:
					if r.pos.distance_to(r.dropped)<=r.RESCUE_RADIUS: r.interact()
					else:
						m=r.pos.direction_to(r.dropped)
						if r.pos.distance_to(r.dropped)>3: r.dash(m)
				r.tick(1.0/60,m,false)
				if r.result!="": break
			print([side,mode,r.result,r.time,r.cargo,r.hp,r.recovered])
			check((r.reward()>0 and r.recovered>0) if mode>=4 else r.reward()==[0,0,2,3][mode],"rota")
	quit(errors)
