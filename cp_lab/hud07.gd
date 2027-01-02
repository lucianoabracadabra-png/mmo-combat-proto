extends Node2D
var lab
var plates=[Rect2(),Rect2()]
var font=ThemeDB.fallback_font
const INK=Color("101b23ed")
const SOFT=Color("b7cbd0")
const GOLD=Color("ffda75")
const BLUE=Color("69dce6")
const RED=Color("ff805f")
func box(x,y,w,h,c):
	draw_rect(Rect2(x,y,w,h),c)
func txt(x,y,s,size=15,c=Color.WHITE,center=false,outline=0):
	var p=Vector2(x,y)
	if center: p.x-=font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x/2
	if outline: draw_string_outline(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,outline,INK)
	draw_string(font,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)
func gauge(x,y,w,h,value,c):
	box(x,y,w,h,Color("33414a"))
	box(x,y,w*clampf(value,0,1),h,c)
func _draw():
	var l=lab
	if not l.ready_view or l.guide: return
	var r=l.r
	var w=get_viewport_rect().size.x
	var h=get_viewport_rect().size.y
	var mid=w/2
	var kit=l.equipped>>1
	var pool=["Ímpeto","Mana","Foco","Energia"][kit]
	var amount=[r.power,r.mana,r.power,r.energy][kit]
	var cap=100 if kit in [1,3] else 3
	var status=["","   Fluxo %d"%r.power,"","   Momentum %d"%r.power][kit]
	box(16,16,273,90,INK)
	txt(30,40,r.ROLES[kit],18)
	txt(210,40,"%d HP"%r.hp,15,BLUE)
	gauge(30,49,245,10,r.hp/100.0,Color("4ed8b0"))
	txt(30,80,"%s %d/%d%s"%[pool,amount,cap,status],14,SOFT)
	gauge(30,88,245,5,float(amount)/cap,BLUE)
	box(w-266,16,250,90,INK)
	txt(w-252,40,("Treino   %d/3"%r.wave if l.practice else l.TITLES[l.choice]),17,GOLD)
	txt(w-92,40,"%04.1f s"%r.time,15)
	txt(w-252,65,"Carga  %d/3     •     Saldo  %d"%[r.cargo,l.bank],15)
	txt(w-252,89,("Defenda a carroça" if l.started else l.equipment.catalog[l.equipped].name) if l.practice else "Posto %.1f m   •   C contrato"%maxf(0,32+r.cart.z),14,SOFT)
	for shot in r.shots:
		var a=shot.p+Vector3.UP
		if not l.cam.is_position_behind(a):
			var start=l.cam.unproject_position(a)
			var end=l.cam.unproject_position(a-shot.dir*1.15)
			var tint=BLUE if kit==1 else GOLD
			draw_line(start,end,Color(tint,0.5),6,true)
			draw_line(start,end,Color.WHITE,2,true)
			draw_circle(start,5,tint)
	var t=r.target
	if r.life[t]>0:
		var distance=r.pos.distance_to(r.mob[t])
		box(mid-170,16,340,77,INK)
		box(mid-170,16,340,3,GOLD)
		txt(mid-156,42,r.NAMES[t],18,GOLD)
		txt(mid+55,42,"%d / %d HP"%[r.life[t],l.maxlife[t]],14)
		gauge(mid-156,50,312,8,float(r.life[t])/maxi(1,l.maxlife[t]),RED)
		txt(mid-156,80,"%.1f m   •   %s"%[distance,"Em alcance" if distance<=r.reach() else "Fora de alcance"],14,BLUE if distance<=r.reach() else GOLD)
		txt(mid+71,80,"L  "+("Fixo" if l.lock_on else "Seguir"),14,SOFT)
	for i in [1-t,t]:
		plates[i]=Rect2()
		if r.life[i]<=0: continue
		var world=r.mob[i]+Vector3.UP*(2.32 if i==0 else 1.88)
		var p=l.cam.unproject_position(world)
		if l.cam.is_position_behind(world) or not Rect2(28,58,w-56,h-190).has_point(p):
			if i==t:
				var a=(r.mob[i]-r.pos).rotated(Vector3.UP,-l.yaw)
				var d=Vector2(a.x,a.z).normalized()
				var at=Vector2(mid,h*0.47)+d*minf((mid-35)/maxf(0.001,abs(d.x)),(h*0.47-123)/maxf(0.001,abs(d.y)))
				draw_colored_polygon(PackedVector2Array([at+d*14,at-d*9+d.orthogonal()*9,at-d*9-d.orthogonal()*9]),GOLD)
			continue
		var x=clampf(p.x,89,w-89)
		var y=maxf(138,p.y-63-32*clampf((l.pitch-40)/40,0,1))
		if i==t and Rect2(x-76,y-29,152,56).intersects(plates[1-i]):
			var other=plates[1-i].get_center().x
			x=other+160 if (x>=other and other<w-246) or other<246 else other-160
			draw_line(Vector2(x,y),p+Vector2(0,6),GOLD,1.5)
		var warn=r.clock[i]>0 or (i==0 and r.spell>0)
		if not (i==t and abs(x-p.x)>90): draw_line(Vector2(x,y),p,Color("ffe083b0") if i==t else Color("27303796"),1.5)
		var rect=Rect2(x-76,y-29,152,57 if warn else 33)
		plates[i]=rect
		draw_rect(rect,INK)
		if i==t or l.hover==i: draw_rect(rect,GOLD if i==t else Color.WHITE,false,2)
		txt(x,y-10,("◆  " if i==t else "")+r.NAMES[i],14,GOLD if i==t else Color.WHITE,true)
		gauge(x-69,y-5,138,5,float(r.life[i])/maxi(l.maxlife[i],1),RED)
		if warn:
			var magic=i==0 and r.spell>0
			var remain=r.spell if magic else r.clock[i]
			var full=1.9 if magic else (1.15 if i==0 else (5.6 if r.upgrade==1 else 3.8))
			txt(x,y+17,"%s  %.1f"%[("MAGIA" if magic else ("GOLPE" if i==0 else "ROUBO")),remain],14,Color("efb6ff") if magic else RED,true)
			gauge(x-69,y+21,138,4,1-remain/full,GOLD)
		var flags=[]
		if r.slow[i]>0: flags.append("Lento")
		if r.opening[i]>0: flags.append("Brecha")
		if r.resonance[i]>0: flags.append("Eco")
		if flags.size(): txt(x,y-34," • ".join(flags),14,BLUE,true,4)
	for f in l.feedbacks:
		if l.cam.is_position_behind(f.pos): continue
		var at=l.cam.unproject_position(f.pos)+Vector2(64 if f.hero else -74,-(0.85-f.life)*74)
		for plate in plates:
			if plate.has_area() and plate.grow(18).has_point(at): at.x=plate.end.x+33 if f.hero else plate.position.x-33
		at.x=clampf(at.x,35,w-35)
		txt(at.x,at.y,"%+d"%-f.loss,24,Color("78f5a3") if f.loss<0 else (RED if f.hero else GOLD),true,6)
	if r.aim>=0:
		box(mid-144,h-204,288,35,INK)
		txt(mid,h-183,"%s   %.1f s"%[r.skill(r.slot).name,r.cast],15,Color.WHITE,true)
		gauge(mid-138,h-176,276,4,1-r.cast/maxf(0.01,r.skill(r.slot).cast+(0.12 if r.gear in [1,3,5] and r.slot<3 else 0.0)),BLUE)
	elif r.time<r.until or r.guard:
		txt(mid,h-179,"GUARDA" if r.guard else r.notice,16,GOLD,true,5)
	var info=l.prompt.text.split("\n")
	var msg=info[-1] if info.size()>1 or l.frozen or r.supplies else "Tab / clique   alvo      •      Q/E ou botão direito   câmera      •      Roda   zoom      •      O   visão      •      Home   restaurar"
	if not l.started and not l.frozen: msg="WASD iniciar   •   Clique / Tab alvo   •   Botão direito girar   •   Roda zoom   •   O visão   •   L seguir"
	box(16,h-150,w-32,57,INK)
	txt(mid,h-129,msg,15,GOLD,true)
	txt(mid,h-105,("F1 Guerreiro     F2 Mago     F3 Arqueiro     F4 Ladino     8 Arma     M Modo     H Ajuda" if not l.started or r.between or not l.active else "Espaço Guarda     F Interagir     X Cancelar     T Auto "+("ON" if r.auto_hit else "OFF")+"     H Habilidades     P Pausa     R Reiniciar"),14,SOFT,true)
	var width=(w-32)/7
	for j in 7:
		var s=r.data[kit][j]
		var x=16+j*width
		var delay=maxf(r.cd[j],0.0 if s.id in ["ROG-006","MAG-007","MAG-013","WAR-013","ROG-008","ARC-010"] else r.gcd)
		var locked=amount<s.cost or (s.id=="ROG-004" and r.power==0)
		var c=SOFT if delay>0 else (RED if locked else BLUE)
		box(x,h-86,width-5,73,INK)
		box(x,h-86,width-5,3,c)
		txt(x+10,h-63,str(j+1),15,c)
		txt(x+34,h-63,s.name,13)
		txt(x+10,h-35,l.bar[j].text.get_slice("\n",2).split("   ")[0],14,c)
		txt(x+width-45,h-35,"−%d"%s.cost if s.cost>0 else "—",14,SOFT)
		if delay>0: gauge(x+9,h-23,width-23,3,1-delay/maxf(maxf(1,s.cd),delay),BLUE)
