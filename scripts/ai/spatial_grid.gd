class_name SpatialGrid
extends RefCounted

## Particionamento espacial 2D (plano XZ) leve para consultas de percepcao de IA em O(k).
## Evita varredura quadratica O(N^2) mantendo fidelidade exata ao alcance de percepcao.

var cell_size: float = 16.0
var _inv_cell_size: float = 1.0 / 16.0
var _buckets: Dictionary = {} # Vector2i -> Array[Dictionary]


func _init(p_cell_size: float = 16.0) -> void:
	cell_size = maxf(2.0, p_cell_size)
	_inv_cell_size = 1.0 / cell_size


func clear() -> void:
	for k in _buckets.keys():
		(_buckets[k] as Array).clear()


func _cell_of(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor(pos.x * _inv_cell_size)), int(floor(pos.z * _inv_cell_size)))


func insert(entry: Dictionary) -> void:
	var pos: Vector3 = entry.get("pos", Vector3.ZERO)
	var key := _cell_of(pos)
	if not _buckets.has(key):
		_buckets[key] = []
	(_buckets[key] as Array).append(entry)


func rebuild(entries: Array[Dictionary]) -> void:
	clear()
	for entry in entries:
		insert(entry)


## Preenche out_buffer (reutilizado para evitar alocacao por frame) com candidatos nas celulas proximas.
func query_radius(center: Vector3, radius: float, out_buffer: Array) -> void:
	out_buffer.clear()
	var span := int(ceil(radius * _inv_cell_size))
	var base := _cell_of(center)
	var r_sq := radius * radius
	for dx in range(-span, span + 1):
		for dz in range(-span, span + 1):
			var key := Vector2i(base.x + dx, base.y + dz)
			if not _buckets.has(key):
				continue
			var bucket: Array = _buckets[key]
			for entry in bucket:
				var p: Vector3 = entry.get("pos", Vector3.ZERO)
				var ex := p.x - center.x
				var ez := p.z - center.z
				if (ex * ex + ez * ez) <= r_sq:
					out_buffer.append(entry)
