extends "res://cp_lab/caravana_03.gd".Expedition

var data=JSON.parse_string(FileAccess.get_file_as_string("res://cp_lab/skills06.json"))
var cd=[0.,0.,0.,0.,0.,0.,0.]
var energy=100.0
var slow=[0.,0.]
var opening=[0.,0.]
var resonance=[0.,0.]
var ward=0
var parry=0.0
var spell=-1.0
var slot=0
var pending=[]
var steering=Vector3.ZERO
var action_dir=Vector3.FORWARD
var hands=[0.,0.]
var movement_action=""
var travelled=0.0
var move_target=0
var move_value=0
var surge=0
var visual_action=0
var visual_release=0
var visual_skill=""
var visual_contact=[0,0]
var visual_contact_pos=[Vector3.ZERO,Vector3.ZERO]
func skill(k):
	return data[role()][k]
func pace(i):
	return super.pace(i)*(0.45 if slow[i]>0 else 1.0)
func resource():
	return [power,mana,power,energy][role()]
func valid_path(p):
	if abs(p.x)>6 or p.z<(-9 if arena else -35) or p.z>5: return false
	if p.distance_to(cart)<1.42: return false
	for i in 2:
		if life[i]>0 and p.distance_to(mob[i])<0.75: return false
	return true
func cancel():
	if aim>=0 or pending.any(func(x): return x.kind=="burst"):
		log_event("Cancelada • "+skill(slot).name)
	aim=-1
	cast=0
	pending=pending.filter(func(x): return x.kind!="burst")
func attack(big):
	use(1 if big else 0,steering)
func use(k,direction):
	if result!="" or between or stop or aim>=0 or dash_time>0 or guard or cd[k]>0: return false
	var s=skill(k)
	var id=s.id
	if gcd>0 and id not in ["ROG-006","MAG-007","MAG-013","WAR-013","ROG-008","ARC-010"]: return false
	if resource()<s.cost:
		log_event("Recurso insuficiente")
		return false
	var d=pos.distance_to(mob[target])
	var max_range=reach()
	if id=="WAR-005": max_range=7
	if id=="WAR-003": max_range=3.2
	if id not in ["WAR-006","WAR-016","MAG-007","MAG-008","MAG-004","ARC-008","ROG-005","ROG-006"]:
		if life[target]<=0 or d>max_range:
			log_event("Sem alvo em alcance")
			return false
	if id=="MAG-013" and (target!=0 or spell<=0):
		log_event("Lacre exige conjuração do Bruto")
		return false
	if id=="ROG-004" and power<1:
		log_event("Ferro Duplo exige Momentum")
		return false
	var toward=pos.direction_to(mob[target])
	if toward==Vector3.ZERO: toward=facing
	action_dir=direction.normalized() if direction.length()>0 else toward
	if id in ["ARC-008","ROG-003","ROG-005"]:
		var lateral=toward.rotated(Vector3.UP,PI/2)
		if lateral.dot(action_dir)<0: lateral=-lateral
		action_dir=lateral if id!="ROG-005" else (lateral-toward).normalized()
	if id=="WAR-005": action_dir=toward
	if id=="MAG-008" and not valid_path(pos+action_dir*3.4):
		log_event("Destino ocupado")
		return false
	slot=k
	visual_action+=1
	visual_skill=id
	heavy=id in ["MAG-005","ARC-007"]
	mark=mob[target]
	planted=true
	aim=target
	cast=s.cast
	if gear in [1,3,5] and cast>0 and k<3: cast+=0.12
	cd[k]=s.cd
	gcd=0.8 if role()==3 else (1.18 if gear in [1,3,5] else 1.0)
	if role() in [0,2]: power-=int(s.cost)
	elif role()==1: mana-=s.cost
	else: energy-=s.cost
	if life[target]>0: facing=toward
	log_event(id+" • "+s.name)
	if cast<=0: hit()
	return true
func disrupt(i):
	if life[i]<=0: return false
	if i==0 and spell>0:
		spell=-1
	elif clock[i]>0:
		clock[i]=-1.0
	else: return false
	if i==0: rest=1.6
	interrupted+=1
	opening[i]=3.0
	log_event("Interrupção confirmada")
	return true
func damage(i,amount):
	var before=life[i]
	super.damage(i,amount)
	if life[i]<before:
		visual_contact[i]+=1
		visual_contact_pos[i]=mob[i]
func strike(i,n,hand=-1):
	if life[i]<=0 or pos.distance_to(mob[i])>reach() or facing.dot(pos.direction_to(mob[i]))<0.1: return false
	if hand>=0:
		hands[hand]=0.18
		log_event("Contato "+("D" if hand==0 else "E"))
	damage(i,n)
	return true
func projectile(i,id,n):
	if life[i]<=0 or pos.distance_to(mob[i])>reach(): return false
	shoot(i,n,false,false)
	shots.back().tag=id
	if id=="ARC-001": power=mini(3,power+1)
	log_event(id+" • soltura")
	return true
func fly(dt):
	for a in shots.duplicate():
		var step=minf(18*dt,a.left)
		var first=-1
		var nearest=INF
		for i in 2:
			if life[i]<=0: continue
			var off=mob[i]-a.p
			var along=off.dot(a.dir)
			var sq=0.5625-off.length_squared()+along*along
			if sq<0: continue
			var t=maxf(0,along-sqrt(sq))
			if along+sqrt(sq)>=0 and t<=step and t<nearest:
				nearest=t
				first=i
		if first>=0:
			var i=first
			var n=a.damage
			if a.tag=="MAG-001":
				resonance[i]=4.0
				power=mini(3,power+1)
			if a.tag in ["MAG-003","ARC-004"]: slow[i]=3.0
			if a.tag=="ARC-010": disrupt(i)
			damage(i,n)
			landed+=1
			shots.erase(a)
		else:
			a.p+=a.dir*step
			a.left-=step
			if a.left<=0: shots.erase(a)
func hit():
	visual_release+=1
	var i=aim
	aim=-1
	var s=skill(slot)
	var id=s.id
	var n=int(s.value)
	if gear==1 and id in ["WAR-001","WAR-002","WAR-003"]: n+=5
	if gear in [3,5] and slot<3: n+=4
	if id in ["MAG-001","MAG-003","MAG-005"]:
		if power>0 and id!="MAG-001":
			n+=4*power
			power=0
		if id=="MAG-005":
			for j in 2:
				if resonance[j]>0 and mark.distance_to(mob[j])<=2.9:
					damage(j,9)
					resonance[j]=0
	match id:
		"WAR-001":
			if strike(i,n): power=mini(3,power+1)
		"WAR-002":
			if strike(i,(n if planted else n-10)+power*10): power=0
		"WAR-003":
			arc_time=0.28
			arc_origin=pos
			arc_direction=facing
			for j in 2:
				if life[j]>0 and pos.distance_to(mob[j])<=3.2 and facing.dot(pos.direction_to(mob[j]))>=0.258819:
					damage(j,n)
					swept+=1
		"WAR-016":
			hp=mini(100,hp+n)
			power=mini(3,power+1)
		"WAR-013","ROG-008":
			if strike(i,n): disrupt(i)
		"WAR-005","WAR-006","ROG-003","ROG-005","ARC-008":
			movement_action=id
			move_target=i
			move_value=n
			travelled=0
			dash_time=0.38 if id=="WAR-005" else (0.09 if id=="ROG-003" else 0.17)
			dash_dir=action_dir
		"MAG-001","MAG-003","ARC-001","ARC-004","ARC-010":
			projectile(i,id,n)
		"MAG-005": explode(mark,2.9,n)
		"MAG-007": ward=n
		"MAG-008": pos+=action_dir*3.4
		"MAG-013":
			if spell>0: disrupt(i)
		"MAG-004": power=mini(3,power+n)
		"ARC-002": projectile(i,id,n if planted else 14)
		"ARC-005":
			if projectile(i,id,n):
				for t in [0.19,0.38]: pending.append({"kind":"burst","t":t,"i":i,"n":n})
		"ARC-007": pending.append({"kind":"rain","t":0.65,"at":mark,"n":n})
		"ROG-001","ROG-004":
			var combo=id=="ROG-004"
			if combo:
				n+=power*4
				power=0
			var first=strike(i,n+(8 if combo and opening[i]>0 else 0),0)
			if first and combo: opening[i]=0
			if first and not combo: power=mini(3,power+1)
			pending.append({"kind":"hand","t":0.18,"i":i,"n":n,"gain":not first and not combo})
		"ROG-006": parry=0.65
		"ROG-013":
			if strike(i,n+(22 if opening[i]>0 else 0),0): opening[i]=0
func hurt(n):
	if ward>0:
		n=maxi(0,n-ward)
		ward=0
	hp=maxi(0,hp-n)
	if n>0 and aim>=0 and skill(slot).id=="MAG-004": cancel()
func impact(i):
	if i==1:
		super.impact(i)
		return
	if parry>0 and facing.dot(pos.direction_to(mob[0]))>0.7:
		parry=0
		blocked+=1
		opening[0]=3.0
		strike(0,int(skill(3).value),1)
		return
	var before=hp
	super.impact(i)
	var loss=before-hp
	hp=before
	hurt(loss)
	if loss>0: pending=pending.filter(func(x): return x.kind!="burst")
	if ward==0 and hp==before and loss>0: log_event("Manto absorveu o golpe")
func clear_encounter():
	pending.clear()
	slow=[0.,0.]
	opening=[0.,0.]
	resonance=[0.,0.]
	ward=0
	spell=-1
	parry=0
	cd=[0.,0.,0.,0.,0.,0.,0.]
	energy=100
	power=0
	mana=100
	movement_action=""
	dash_time=0
func next_wave():
	super.next_wave()
	clear_encounter()
func depart(heal):
	super.depart(heal)
	clear_encounter()
func tick(dt,move,shield_up):
	if result!="" or between: return
	for j in 7: cd[j]=maxf(0,cd[j]-dt)
	for j in 2:
		for arr in [opening,resonance,slow,hands]: arr[j]=maxf(0,arr[j]-dt)
	parry=maxf(0,parry-dt)
	energy=minf(100,energy+12*dt)
	if not stop and wave>=2 and life[0]>0:
		if spell>0:
			spell-=dt
			if spell<=0:
				hurt(17)
				log_event("Descarga do Bruto")
		elif rest<=0 and clock[0]<0 and surge!=wave:
			spell=1.9
			surge=wave
		if spell>0: rest=dt+0.01
	if life[0]<=0: spell=-1
	for p in pending.duplicate():
		p.t-=dt
		if p.t>0: continue
		pending.erase(p)
		match p.kind:
			"rain": explode(p.at,3.1,p.n)
			"hand":
				if strike(p.i,p.n,1) and p.gain: power=mini(3,power+1)
			"burst":
				if facing.dot(pos.direction_to(mob[p.i]))>0.4 and not shield_up: projectile(p.i,"ARC-005",p.n)
				else: pending=pending.filter(func(x): return x.kind!="burst")
	var before=pos
	var walking=movement_action!=""
	if walking and not valid_path(pos+dash_dir*minf(dt,dash_time)*16): dash_time=0
	super.tick(dt,Vector3.ZERO if walking else move,shield_up)
	if walking:
		travelled+=before.distance_to(pos)
		if movement_action=="WAR-005" and pos.distance_to(mob[move_target])<1.55: dash_time=0
		if dash_time<=0:
			if movement_action=="WAR-005": strike(move_target,move_value)
			if movement_action=="ROG-003" and travelled>1.2 and strike(move_target,move_value,0):
				power=mini(3,power+1)
				opening[move_target]=3.0
			movement_action=""
	if life[0]<=0: spell=-1
	if stop or between:
		pending.clear()
		movement_action=""
