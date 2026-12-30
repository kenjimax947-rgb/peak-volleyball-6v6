extends RefCounted
## The decorative architecture, colours and court treatments are game art.
## The named halls and their references are documented in 场馆参考.md.
enum { GROVE, GABLE, TIDE, FAN, LATTICE, VAULT }
const HALLS = {
	"杭州电子科技大学信息工程学院": ["湖畔运动馆", TIDE, "0e568c", "5de3fb", "b8ceef"],
	"浙江科技大学": ["小和山体育馆", FAN, "4d418f", "ffa493", "f5d6ad"],
	"浙江理工大学": ["下沙校区体育馆", LATTICE, "88315a", "ffc3b4", "c58fac"],
	"西湖大学": ["云谷校区体育馆", VAULT, "036c72", "8cfff5", "b7d4ed"],
	"浙江农林大学": ["东湖校区体育馆", GROVE, "06765f", "97edb9", "ca9759"],
	"浙江大学": ["紫金港体育馆", VAULT, "243e96", "ffcf69", "d9a560"],
	"杭州师范大学": ["仓前体育馆", GABLE, "6e469e", "eec0ff", "e4e6ec"],
	"浙江工业大学": ["屏峰体育馆", LATTICE, "365e91", "ffc988", "93abb9"],
	"宁波大学": ["周亦卿综合体育馆", TIDE, "005e91", "81edff", "cedfeb"],
	"温州大学": ["茶山综合体育馆", GABLE, "ac4230", "ffdc99", "cb9051"],
	"浙江师范大学": ["水幔主题馆", TIDE, "166286", "73e6ea", "d8e4f3"],
	"浙江工商大学": ["文体中心", FAN, "105abb", "ffd967", "f5b865"],
	"杭州电子科技大学": ["杭电体育馆", LATTICE, "3043a1", "6cfbff", "7bbed6"],
}
const CITIES = {
	"杭州": ["钱塘", GABLE, "27659d"], "宁波": ["甬江", TIDE, "186099"],
	"温州": ["瓯江", TIDE, "a34440"], "金华": ["婺州", VAULT, "975125"],
	"湖州": ["太湖", GROVE, "128372"], "嘉兴": ["南湖", GABLE, "994056"],
	"绍兴": ["兰亭", GABLE, "34778e"], "台州": ["天台", FAN, "8f4656"],
	"丽水": ["括苍", GROVE, "217659"], "舟山": ["海岛", TIDE, "096899"],
	"衢州": ["三衢", LATTICE, "6852a5"]
}

static func title(school: String, city: String) -> String:
	if HALLS.has(school):
		return HALLS[school][0]
	return (CITIES[city][0] if CITIES.has(city) else city) + "主题馆"

static func design(school: String, city: String) -> Array:
	if HALLS.has(school):
		var h: Array = HALLS[school]
		return [h[1], Color(h[2]), Color(h[3]), Color(h[4])]
	var town: Array = CITIES.get(city, CITIES["杭州"])
	var key := school.hash()
	var style := (int(town[1]) + key % 6) % 6
	var base := Color(town[2])
	var hue := fposmod(base.h + float((key >> 4) % 51 - 25) / 200., 1.)
	var dye := Color.from_hsv(hue, 0.78, 0.52 + float((key >> 12) % 16) * .01)
	var accent := Color.from_hsv(fposmod(hue + .08, 1.), .51, 1.)
	var frame := Color("e0a46c") if style in [GROVE, FAN] else Color("b9d1ed")
	return [style, dye, accent, frame]


