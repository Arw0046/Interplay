extends RefCounted
class_name EffectsExecutor

# In your real game, this will talk to inventory/quests/flags/etc.
var flags: Dictionary = {"has_passcode": true}
var skills: Dictionary = {"Speech": 50, "lockpick": 20}
var items: Dictionary = {"passcode": 0}


func apply_all(effects: Array) -> void:
	for e_any in effects:
		if typeof(e_any) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = e_any
		var t := String(e.get("type",""))
		match t:
			"SET_FLAG":
				flags[String(e.get("key",""))] = bool(e.get("value", true))
			"GIVE_ITEM":
				var item := String(e.get("item_id",""))
				var amount = int(e.get("amount", 1))

				if item == "":
					continue
				items[item] = int(items.get(item, 0)) + max(0, amount)
			"TAKE_ITEM":
				var item := String(e.get("item_id",""))
				var amount = int(e.get("amount", 1))

				if item == "":
					continue
					var cur = int(items.get(item,0))
					var next = cur - max(0, amount)

					if next <= 0:
						items.erase(item)
					else:
						items[item] = next
				items[item] = int(items.get(item, 0)) + max(0, amount)
			"START_QUEST":
				flags["quest:%s:started" % String(e.get("quest_id",""))] = true
			"COMPLETE_QUEST":
				flags["quest:%s:complete" % String(e.get("quest_id",""))] = true
			_:
				pass