class_name PFRegistry
extends RefCounted

static var _effects: Array[PFFx.PFFxEffect] = []


static func _ensure_loaded() -> void:
	if not _effects.is_empty():
		return
	_effects = [
		PFFxCampfire.new(),
		PFFxTorch.new(),
		PFFxSmallExplosion.new(),
		PFFxCartoonPow.new(),
		PFFxSwordSlash.new(),
		PFFxHammerSmash.new(),
		PFFxHitSpark.new(),
		PFFxFrostNova.new(),
		PFFxLightningStrike.new(),
		PFFxPortal.new(),
		PFFxWaterfall.new(),
		PFFxHologram.new(),
		PFFxRain.new(),
	]


static func list_effects() -> Array[PFFx.PFFxEffect]:
	_ensure_loaded()
	return _effects


static func list_ids() -> Array[String]:
	_ensure_loaded()
	var ids: Array[String] = []
	for fx in _effects:
		ids.append(str(fx.get_fx_meta().get("id", "")))
	return ids


static func get_effect(effect_id: String) -> PFFx.PFFxEffect:
	_ensure_loaded()
	for fx in _effects:
		if str(fx.get_fx_meta().get("id", "")) == effect_id:
			return fx
	return null
