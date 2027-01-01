## PlainText: turns the engine's technical debrief lines into wording a player understands (the engine's own strings stay technical for logs/tests).
extends RefCounted

static func plain(s: String) -> String:
	var out := s
	for rule in [
		["you were at \\(\\d+,\\s*\\d+\\),?\\s*", ""],
		["\\s+at \\(\\d+,\\s*\\d+\\)", ""],
		["distance \\d+ from it;?\\s*", ""],
		["suspicion (\\d+) -> (\\d+) \\(limit (\\d+)\\)", "alert meter $2 of $3"],
		["\\bticks\\b", "steps"],
		["\\btick\\b", "step"],
		["\\bTicks\\b", "Steps"],
		["\\bTick\\b", "Step"],
		["\\bg(\\d+)\\b", "guard $1"],
		["\\bc(\\d+)\\b", "camera $1"],
		["([Cc])amera camera", "$1amera"],
		["([Gg])uard guard", "$1uard"],
	]:
		var re := RegEx.new()
		re.compile(rule[0])
		out = re.sub(out, rule[1], true)
	return out
