extends "res://src/art/procedural_pixel_factory.gd"
## Each action is drawn at world resolution. The bow, membrane fingers,
## segmented armour and hanging talismans have independent pivots.
const Grid = preload("res://src/art/sprite_canvas.gd")
const Map = preload("res://src/core/dungeon_generator.gd")
const NIGHT := Color("#100e21")
const VELVET := Color("#2a1d3c")
const SLATE := Color("#404667")
const BLUE := Color("#647a95")
const EDGE := Color("#abbcd1")
const GILT := Color("#efa34b")
const AMBER := Color("#a85c38")
const BONE := Color("#f2e0a7")
const WHITE := Color("#fffbd7")
const MARROW := Color("#b88c6a")
const LACQUER := Color("#7b1837")
const VERMILION := Color("#d33140")
const CORAL := Color("#ff6848")
const TEAL := Color("#27616b")
const JADE := Color("#46b7aa")
const ICE := Color("#adfff2")
const AUBERGINE := Color("#4d2b65")
const LILAC := Color("#a971d3")
const WISTERIA := Color("#e6c1ff")
const INKS := {
	"#":NIGHT,"v":VELVET,"s":SLATE,"b":BLUE,"l":EDGE,"o":AMBER,"g":GILT,"a":BONE,
	"*":WHITE,"m":MARROW,"r":LACQUER,"R":VERMILION,"!":CORAL,"t":TEAL,"j":JADE,
	"+":ICE,"p":AUBERGINE,"P":LILAC,"w":WISTERIA
}
const FRAMES: int = 6


static func frame(kind: int, pose: int) -> CanvasTexture:
	return generated_asset(StringName("wuwang_actor_%d_%d" % [kind,pose]), _body.bind(kind,pose))


static func arrow() -> CanvasTexture:
	return generated_asset(&"tomb_arrow", _arrow)


static func _arrow() -> Image:
	var b := Grid.new(Vector2i(37,9))
	b.stamp(0,0,[
		"............................r!.......",
		"..R!!........................g!......",
		"...rRR!.....................gRag!....",
		"..RrRRRR!.................raR!!**g...",
		"!!!aa*******************************a",
		"..RrRRRR!.................raR!!**g...",
		"...rRR!.....................gRag!....",
		"..R!!........................g!......",
		"............................r!......."
	],INKS)
	return b.image


static func _body(kind: int, pose: int) -> Image:
	match kind:
		Map.ARCHER: return _archer(pose)
		Map.BAT: return _bat(pose)
		Map.SHIELD: return _sentinel(pose)
		_: return _sorcerer(pose)


static func _boots(b: Grid, left: int, right: int, stride: int, greaves: bool) -> void:
	for side: int in [-1,1]:
		var x: int = (left if side < 0 else right) + side * stride
		b.stroke([side * 4,-13,x-side,-7,x,-3],NIGHT,7)
		b.stroke([side * 4,-13,x-side,-7,x,-3],SLATE if greaves else MARROW,4)
		b.stroke([x,-8,x,-3],BLUE if greaves else BONE,2)
		b.px(x-3,-4,NIGHT,8,5)
		b.px(x+5,-2,NIGHT,2,3)
		b.px(x-2,-3,VELVET,6,3)
		b.px(x,-3,BLUE,3)
		b.px(x-1,-1,AMBER,6)
		b.px(x+3,-2,GILT,2)
		for j: int in (2 if greaves else 1):
			b.px(x-3,-9+j*3,NIGHT,7,3)
			b.px(x-3,-9+j*3,TEAL if greaves else MARROW,7,2)
			b.px(x,-9+j*3,GILT if greaves else BONE,3)


static func _archer(pose: int) -> Image:
	var b := Grid.new(Vector2i(64,50))
	var rest := Vector2(29,49)
	var dy: int = [0,1,-1,0,5,2][pose]
	var dx: int = [0,0,-2,3,-5,-3][pose]
	var draw: bool = pose == 2
	b.origin = rest
	_boots(b,-5,5,int(draw)*3,false)
	b.origin = rest + Vector2(dx,dy)
	# Scarlet scarf, long tattered mantle, fletched arrows behind shoulder.
	var ripple: int = [0,3,-4,4,7,0][pose]
	b.ribbon(Vector2(-3,-24),Vector2(-14,-23),Vector2(-14,-14+ripple),Vector2(-28,-17+ripple),6,LACQUER,0.6)
	b.ribbon(Vector2(-3,-24),Vector2(-14,-24),Vector2(-14,-14+ripple),Vector2(-28,-17+ripple),3,CORAL)
	b.shape([-7,-25,-15,-9,-9,-12,-10,-7,-2,-14,3,-23],NIGHT)
	b.shape([-6,-23,-12,-12,-7,-14,-8,-10,-3,-15],SLATE)
	for i: int in 3:
		var x: int = -18+i*3
		var y: int = -34-i*2
		b.stroke([x,y,-4,-17],MARROW)
		b.stroke([x-1,y-1,x+1,y+2],LACQUER,3)
		b.stroke([x-1,y-1,x+1,y+2],CORAL)
	b.stroke([-12,-26,-6,-15],NIGHT,7)
	b.stroke([-12,-26,-6,-15],AMBER,5)
	b.stroke([-10,-26,-5,-17],GILT,2)
	b.stroke([-14,-24,-9,-27],BONE,2)
	b.disc(0,-18,7,8,NIGHT)
	b.px(-4,-21,VELVET,9,10)
	for i: int in 3:
		b.stroke([-3,-21+i*3,1,-19+i*3,5,-21+i*3],MARROW,2)
		b.px(1,-20+i*3,BONE,3)
	b.px(-6,-14,NIGHT,13,4)
	b.px(-6,-13,LACQUER,13,2)
	b.px(1,-14,GILT,4,3)
	b.px(2,-13,CORAL)
	var bow: int = [14,14,19,16,11,13][pose]
	var hand_y: int = -21 + int(pose == 4)*4
	var string_x: int = -7 if draw else bow - 6
	b.stroke([4,-22,bow,hand_y],NIGHT,5)
	b.stroke([4,-22,bow,hand_y],MARROW,3)
	b.stroke([4,-22,bow,hand_y],BONE)
	for side: int in [-1,1]:
		var y: int = hand_y+side*19
		var tip: int = bow-8
		b.stroke([tip,y,string_x,hand_y],CORAL if draw else MARROW)
		b.stroke([bow,hand_y,bow+2,hand_y+side*6,bow-1,hand_y+side*12,tip,y,tip+1,y+side*2],NIGHT,4)
		b.stroke([bow,hand_y,bow+2,hand_y+side*6,bow-1,hand_y+side*12,tip,y,tip+1,y+side*2],AMBER,2)
		b.stroke([bow+1,hand_y,bow+2,hand_y+side*7,bow-1,hand_y+side*12,tip,y],GILT)
		b.stroke([tip+4,y-side*4,tip,y,tip+1,y+side*2],CORAL,2)
		b.px(bow,hand_y+side*6,BONE,4)
	b.px(bow-1,hand_y-2,NIGHT,4,6)
	b.px(bow,hand_y-1,BONE,3,4)
	b.px(bow+1,hand_y-1,WHITE,2)
	# Shadow hood and distinct grinning ivory mask.
	b.stamp(-11,-43,[
		"......#########.....",
		"....##bbbbllbbb##...",
		"...#lbsssssssbbbl#..",
		"..#bssvvvvvsssbblb#.",
		".#bsvvvvvvvvvvsbbbl#",
		".#sssvvvssbbbloogg#.",
		"#ssvvsvsboggaaa###..",
		"#svvvssog#maaa**ma#.",
		"#svvvbog#maaaaaaaa#.",
		"#vsvbo##mam####aa##.",
		"#svbo#vmam#rR!#a#R#.",
		"#vbo#vvmma#R*a#a#!#.",
		"#vo#vvv#maa##ma#m#..",
		"#g#vvvsv#maaaam#ma#.",
		".#vvsvs#v#omaaaama#.",
		".#bsss##v#vm#m#a#a#.",
		"#bsv##rr#v#mammam#..",
		"####rRRRr#voommm#...",
		"..#rR!!!RRr#####....",
		".#rrRRR!!!RRRRR#....",
		"..###rrRRRRrr##....."
	],INKS)
	if pose == 4:
		b.px(0,-33,NIGHT,4,2)
		b.px(5,-33,NIGHT,3,2)
	b.stroke([-6,-22,-11,-18,string_x,hand_y+1],NIGHT,5)
	b.stroke([-6,-22,-11,-18,string_x,hand_y+1],MARROW,3)
	b.stroke([-5,-22,-10,-19,string_x,hand_y+1],BONE)
	b.disc(-6,-22,4,4,SLATE)
	b.stroke([-10,-23,-6,-26,-3,-24],BLUE,2)
	b.px(-8,-25,EDGE,3)
	b.px(-7,-22,GILT,2,2)
	if pose not in [3,4]:
		b.px(string_x,hand_y-1,VERMILION,bow+6-string_x,2)
		b.px(string_x,hand_y-1,BONE,bow+6-string_x)
		b.shape([bow+4,hand_y-4,bow+11,hand_y-1,bow+4,hand_y+3],CORAL)
		b.px(bow+5,hand_y-1,WHITE,4)
		if draw:
			b.glint(Vector2(bow+8,hand_y-1),4,WHITE)
	return b.image


static func _bat(pose: int) -> Image:
	var b := Grid.new(Vector2i(58,44),Vector2(28,23))
	var beat: int = [-17,11,-21,-8,15,-2][pose]
	var folded: bool = pose == 3 or pose == 4
	for side: int in [-1,1]:
		var reach: int = (17 if folded else 27) * side
		var wrist: int = (12 if folded else 15) * side
		var lift: int = mini(beat - 1,beat / 2 - 6) if beat > 0 else beat + 3
		var claw: int = 8 + beat / 2
		var last: int = clampi(beat+12, -6, 19)
		# Three scallops, fanned from the little finger at the upper joint.
		b.shape([side*4,2, wrist,lift,reach,beat,reach-side*3,last,
			side*20,last-4,side*17,last-2,side*15,claw+5,side*11,claw,side*6,claw+5],NIGHT)
		b.shape([side*5,2,wrist,lift,reach-side,beat+1,reach-side*4,last-3,
			side*19,last-6,side*15,claw+1,side*11,claw-2,side*7,claw+2],LACQUER)
		b.shape([wrist,lift+2,reach-side,beat+1,reach-side*4,last-6],VERMILION)
		b.shape([wrist,lift+2,side*15,claw,side*10,claw-4],VERMILION)
		b.stroke([side*5,1,wrist,lift,reach,beat],NIGHT,4)
		b.stroke([side*5,1,wrist,lift,reach,beat],LACQUER,2)
		b.stroke([side*4,0,wrist,lift-1,reach,beat-1],CORAL)
		b.stroke([wrist,lift,wrist+side*2,lift-3],GILT)
		b.px(wrist,lift-2,BONE,2)
		b.stroke([wrist,lift+1,side*15,claw+1],NIGHT)
		b.stroke([wrist,lift+1,side*7,claw+3],VELVET,2)
		b.stroke([wrist+side,lift+2,side*17,claw-3],CORAL)
		if pose == 2:
			b.stroke([side*6,1,wrist,lift,reach,beat],BONE)
		b.stroke([side*3,5,side*3,9,side*6,8],AMBER,2)
		b.px(side*6,7,BONE)
	b.ribbon(Vector2(-3,4),Vector2(-9,11),Vector2(-8,17),Vector2(-17,14+beat/4),4,VERMILION,1)
	b.disc(0,2,7,6,NIGHT)
	b.disc(0,3,5,4,VELVET)
	b.disc(2,4,3,3,LACQUER)
	b.stroke([-3,3,1,6,5,3],GILT)
	b.origin += Vector2(4 if folded else 1, 2 if pose == 3 else 0)
	b.stamp(-9,-13,[
		"#...............#..",
		"#R#...........#R#..",
		"#r!#..#..##..#!r#..",
		".#rR##R##!###Rr#...",
		".#vrrRr!RrRRrrv#...",
		".#svrrRga!Rrvvs#...",
		".#bsvvrg*grvvsb#...",
		"..#b#vvrgrvv#b#....",
		".#v!!##vrv##!!v#...",
		".#v!a*!#v#!*a!v#...",
		".##v!a!###!!av##...",
		"#rs#vr#####rv#sr#..",
		".#vsvv#mmm#vvsv#...",
		"..##vv#a#*#vv##....",
		"....##a###a##......",
		".......###........."
	],INKS)
	if pose == 2:
		b.disc(0,0,4,3,NIGHT)
		b.px(-2,0,CORAL,5,2)
		b.px(-3,-2,WHITE,2,3)
		b.px(2,-2,WHITE,2,3)
	return b.image


static func _sentinel(pose: int) -> Image:
	var b := Grid.new(Vector2i(68,58),Vector2(30,57))
	var dy: int = [0,1,2,2,7,1][pose]
	var dx: int = [0,0,-3,5,-4,-2][pose]
	var root: Vector2 = b.origin
	_boots(b,-7,6,int(pose == 3)*3,true)
	b.origin += Vector2(dx,dy)
	b.shape([-9,-30,-21,-11,-14,-14,-15,-8,3,-16,8,-29],NIGHT)
	b.shape([-7,-30,-18,-14,-13,-16,-14,-11,1,-19,4,-26],LACQUER)
	b.stroke([-10,-26,-15,-17,-9,-19],VERMILION)
	b.disc(0,-22,12,13,NIGHT)
	b.disc(0,-22,10,11,TEAL)
	for i: int in 4:
		var y: int = -24 + i*4
		b.stroke([-9,y,0,y+3,8,y],NIGHT,4)
		b.stroke([-9,y,0,y+3,8,y],TEAL,2)
		b.stroke([-9,y-1,0,y+2,8,y-1],JADE if i != 1 else GILT)
	b.px(-3,-17,AMBER,6,4)
	b.px(-2,-17,GILT,5,3)
	b.px(-1,-16,TEAL,2)
	b.disc(-11,-21,6,7,NIGHT)
	b.stroke([-12,-19,-13,-12],SLATE,6)
	for j: int in 3:
		b.stroke([-16,-25+j*3,-11,-27+j*3,-6,-25+j*3],NIGHT,4)
		b.stroke([-16,-25+j*3,-11,-27+j*3,-6,-25+j*3],TEAL,2)
		b.stroke([-16,-26+j*3,-11,-28+j*3,-6,-26+j*3],GILT if j == 0 else JADE)
	# Short gilded blade, held behind the tall bronze mask.
	b.stroke([-17,-11,-6,-17],NIGHT,4)
	b.stroke([-17,-11,-6,-17],AMBER)
	b.stroke([-10,-19,-6,-13],GILT,2)
	b.shape([-9,-17,3,-26,10,-26,-6,-14],EDGE)
	b.stroke([-7,-16,9,-25],BONE)
	b.disc(-12,-14,4,3,NIGHT)
	b.px(-14,-15,SLATE,6,3)
	b.px(-13,-16,BLUE,5)
	# Long horsehair crest whips forward with the bash.
	b.ribbon(Vector2(-1,-42),Vector2(-4,-58),Vector2(-15,-55),Vector2(-23,-39+dy),10,LACQUER)
	b.ribbon(Vector2(-1,-42),Vector2(-4,-57),Vector2(-15,-55),Vector2(-23,-39+dy),7,VERMILION)
	b.ribbon(Vector2(-2,-47),Vector2(-8,-58),Vector2(-16,-54),Vector2(-24,-43+dy),3,CORAL)
	b.stamp(-11,-46,[
		"..........gag........",
		"........##ogo##......",
		"......##jttgatt##....",
		".....#jttttgagttj#...",
		"....#jttvvvogoottj#..",
		"...#jtvvvsboagvtttj#.",
		"..#gtvsbjjjgagjjjts#.",
		".#gjjtttvvooaootttjg#",
		"#oogggaaaaagagaaaaggo",
		".##ttvvv###vgv###vv#.",
		".#jtts#r!!!###!!!r#..",
		"#jtvvs#vR!!#t#R!!v#..",
		"#oggggo##v#tjg#v##...",
		"#jtvvst#jt#oag#tj#...",
		"#oggggo#vjtvgvtjv#...",
		".#tvsjt#v#g#g#g#v#...",
		".#oggo###vvgogvv#....",
		"..###rRR########.....",
		".....##rrrrrr##......"
	],INKS)
	b.origin = root + Vector2([11,11,8,19,9,8][pose],[-20,-19,-23,-20,-9,-20][pose])
	if pose == 4:
		b.stroke([-10,0,12,2],NIGHT,9)
		b.stroke([-10,0,12,2],TEAL,6)
		b.stroke([-10,-2,12,0],GILT,2)
		b.disc(1,-3,5,4,AMBER)
		b.stroke([-3,-6,2,-3,6,-6],BONE)
		return b.image
	# Carved beast face and raised brass rim. The eyes illuminate on wind-up.
	for r: int in 5:
		var col: Color = [NIGHT,GILT,AMBER,VELVET,TEAL][r]
		var w: int = 12-r
		var h: int = 19-r
		b.shape([-w,-h+4,-3,-h,5,-h+1,w,-h+5,w,h-8,w-4,h-4,1,h,-w,h-8],col)
	b.stroke([-8,-12,0,-15,8,-11,8,9,1,14,-8,8,-8,-12],JADE)
	for side: int in [-1,1]:
		b.stroke([side*5,-10,side*10,-15,side*12,-21],NIGHT,4)
		b.stroke([side*5,-10,side*10,-15,side*12,-21],GILT,2)
		b.stroke([side*9,-14,side*12,-21],BONE)
		for j: int in 3:
			b.disc(10*side,j*8-9,1,1,AMBER)
			b.px(10*side,j*8-10,BONE)
	b.stamp(-8,-12,[
		".......ogo.......",
		".gg...ogago...gg.",
		"ogaoggggaggggoago",
		".ogaagooaoogaago.",
		"oooggagggggaggooo",
		"ogooogaaogaagooog",
		"oag###ogago###gao",
		".og+jj#oao#jj+go.",
		"..og++#ggg#++go..",
		"ogo###oaga o###og",
		"oggggoogag oogggo",
		".goov#ooo#o#voog.",
		".oggv##gag##vggo.",
		"..oa#v#####v#ao..",
		"..#agoaaaaagoag#.",
		"..#ga########ag#.",
		"...#a#gvovg#a#...",
		"...#g#oogoog#....",
		"....ogo###ogo....",
		".....ogga ggo....",
		".......gag.......",
		"........g........"
	],INKS)
	if pose == 2:
		for side: int in [-1,1]:
			b.glint(Vector2(side*4,-4),3,WHITE)
	return b.image


static func _sorcerer(pose: int) -> Image:
	var b := Grid.new(Vector2i(64,62),Vector2(30,61))
	var float_y: int = [0,-2,-4,1,4,1][pose]
	var lean: int = [0,0,-2,3,-3,-4][pose]
	var swirl: int = [0,3,-3,6,4,0][pose]
	var cold: Color = CORAL if pose == 2 else JADE
	var tip: Color = BONE if pose == 2 else ICE
	for i: int in 3:
		var x: int = -5+i*5
		b.ribbon(Vector2(x,-16),Vector2(x+4,-9),Vector2(x-4,-6),Vector2(x+swirl-6,-1),5,TEAL,1)
		b.px(x+swirl,-4,JADE,2)
	b.origin += Vector2(lean,float_y)
	for side: int in [-1,1]:
		b.ribbon(Vector2(-3,-26),Vector2(-21,side*7-23),Vector2(-11,-7),Vector2(-26,-9+swirl+side*4),7,VELVET)
		b.ribbon(Vector2(-3,-26),Vector2(-21,side*7-23),Vector2(-11,-7),Vector2(-26,-9+swirl+side*4),3,LILAC)
	b.shape([-7,-32,6,-31,10,-16,16,-6,9,-8,7,-4,1,-7,-5,-3,-6,-8,-15,-5,-9,-13],NIGHT)
	b.shape([-6,-30,5,-30,7,-16,12,-8,7,-10,6,-6,1,-8,-4,-5,-3,-10,-12,-7,-6,-15],AUBERGINE)
	b.shape([0,-26,4,-26,5,-12,1,-8,-2,-10],VELVET)
	b.stroke([-7,-30,2,-24,8,-29],GILT,2)
	b.stroke([2,-25,2,-14,-5,-10],GILT)
	b.stroke([-8,-18,5,-18],LACQUER,4)
	b.px(-5,-20,GILT,4,4)
	b.px(-4,-19,CORAL,2,2)
	# Bronze bell staff with two counter-rotating tongues of cold fire.
	var x: int = 16 + lean
	var y: int = -37+float_y
	b.stroke([x-3,-5,x,y],NIGHT,4)
	b.stroke([x-3,-5,x,y],AMBER,2)
	b.stroke([x-2,-8,x+1,y],GILT)
	b.disc(x,y,7,8,NIGHT)
	b.disc(x,y,6,7,GILT)
	b.disc(x,y,5,6,VELVET)
	for side: int in [-1,1]:
		b.stroke([x+side*3,y+3,x+side*8,y-4,x+side*7,y-9],AMBER,2)
		b.px(x+side*7,y-7,BONE,2,3)
		b.ribbon(Vector2(x,y+4),Vector2(x+side*10,y),Vector2(x-side*4,y-3),Vector2(x+swirl,y-13),6,cold,0.5)
	b.disc(x,y,3,4,tip)
	b.glint(Vector2(x,y),5,WHITE)
	b.px(x-3,y+7,GILT,6,3)
	b.stroke([4,-26,x-1,-25+float_y],NIGHT,7)
	b.stroke([4,-26,x-1,-25+float_y],AUBERGINE,4)
	b.px(x-3,-27+float_y,BONE,5,4)
	b.px(x-3,-27+float_y,WHITE,4)
	# Long Taoist crown, pendant scripture and featureless smoked-glass face.
	b.stamp(-11,-53,[
		"..........gag......",
		".......##ogago##...",
		"......#Ppgp*pgpP#..",
		".....#PpvgpppgvpP#.",
		".....#ppvpgpgpvvP#.",
		"....#gppvvgagvvppg#",
		"....#goovvogo vogg#",
		"...#pPgggggaggggpp#",
		"..#PpppvgoaaagvpppP#",
		".#ppPPppgoR*RgppPPp#",
		"#gggggggogaRaggggggg",
		"ogaaaaaagaaRaaagaaag",
		"###pPvvv#agRag#vvP##",
		".#pPvv##vgaRagv##vP#",
		".#pPv#jjjgaRag#jjjv#",
		"#ppPv#j++gagag++jvP#",
		"#pPPvv###gaRag###vp#",
		"#pPvvpvvvgaRagvvvpP#",
		"#gPvvPpvv#aga#vvpPg#",
		"#agpPpPpp#ggg#pPpga#",
		".#opgPgPpp###pPgpo#.",
		"..#pgooooggggooog#..",
		"..#pPpppPpPpPppppP#."
	],INKS)
	var hand: int = -13 if pose != 2 else -18
	var up: int = -22 if pose != 2 else -35
	b.stroke([-6,-26,hand,up+4],NIGHT,10)
	b.stroke([-6,-26,hand,up+4],AUBERGINE,8)
	b.stroke([-6,-29,hand,up+1],LILAC)
	b.stroke([hand-3,up,hand+3,up+2],GILT,2)
	b.px(hand-2,up-3,BONE,4,4)
	b.px(hand+1,up-6,BONE,2,4)
	for i: int in (3 if pose == 2 else 1):
		var ax: int = hand-3 + i*6
		var ay: int = up+1-i*2
		b.px(ax,ay,AMBER,5,12)
		b.px(ax,ay,BONE,4,11)
		b.px(ax+1,ay+2,VERMILION,2)
		b.stroke([ax+1,ay+4,ax+2,ay+6,ax+1,ay+8],VERMILION)
	return b.image
