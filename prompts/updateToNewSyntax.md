Please upgrade the code in @src to the new LiveTime syntax. Make sure the app compiles. If you encounter additional outdated syntax that needs to be updated, append them to this list.

Before	After
for 3 as r	for r to 3
for start to end as x	for x = start to end
for start to end	for i = start to end
for end	for end
for list.length backwards as item	for item to list.length step -1
for list as item	for item in list
for list	for list
for vector cells[pos]	for vector cells[.]
if a > b: print "Hello"	if a > b then print "Hello"
Platform	system
where	filter:
orderBy	sortBy
select	map
audio	sounds
contains	includes
Time.frame	Time.ticks
data.	media.
DateTime	Date
isInsideRectangle	insideRectangle
drawImage position:{0,0}	drawImage pos:{0,0}
ParticleSystem(position:)	ParticleSystem(position:) (unchanged, does not take pos:)
players	app.players
me	this
joinToString	mapAndJoin
for list -> item	for item in list
for start to end <- i	for i = start to end
for n: statement	for i to n (statement on the next line)
if a: b; else (newline) if c: d	if a (newline) b (newline) else if c (newline) d
math.clamp(x, min:a, max:b)	x atLeast a atMost b
vector.rounded	vector.round
Image.rotateIcon	media.rotateIcon
onTouchDown pos, size, angle	onTouchDown pos, size (no rotated variant)
click pos by player	click pos, user:player.playerIndex
for list backwards (with . as item)	for i to list.length step -1 (let item = list[i])
for list -> statement	for i to list.length (statement on the next line)
canvas {width, height} (draw functions in the block)	html.canvas width:w, height:h (draw with canvas.drawX in the block, start with canvas.clear; . is the Canvas there)
drawText text {x,y} size:20	canvas.drawText text, pos:{x,y}, font:CanvasFont (create once, e.g. as member: CanvasFont font = {size:20})
drawRectangle {x,y} size:{w,h} color:c	canvas.drawRectangle pos:{x,y}, size:{w,h}, color:c
