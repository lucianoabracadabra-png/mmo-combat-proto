class_name DataValidator
extends RefCounted

## Acusa no boot referências quebradas entre classes, especializações, habilidades e monstros.


static func run(db: Node) -> Array[String]:
	var errors: Array[String] = []
	for class_id in db.classes:
		var cls: Dictionary = db.classes[class_id]
		for skill_id in cls.get("skill_ids", []) + [cls.get("basic_attack_id", "")]:
			if not db.skills.has(skill_id):
				errors.append("Classe %s usa habilidade inexistente: %s" % [class_id, skill_id])
	for spec_id in db.specs_60:
		var sp: Dictionary = db.specs.get(spec_id, {})
		if not db.skills.has(str(sp.get("signature_skill_id", ""))):
			errors.append("Especialização sem assinatura: %s" % spec_id)
		if not db.classes.has(str(sp.get("class_id", ""))):
			errors.append("Especialização sem classe: %s" % spec_id)
	for wave in db.waves_data.get("waves", []):
		for entry in wave.get("spawns", []):
			if not db.monsters.has(entry.get("id", "")):
				errors.append("Onda usa monstro inexistente: %s" % entry.get("id", ""))
	for message in errors:
		push_error("[DataValidator] " + message)
	return errors
