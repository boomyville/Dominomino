extends RefCounted
## How an enemy dies: a shader plays over its sprite while `progress` goes from 0 to 1 (death_layer.gd draws it).
## Each death type is a shader in shaders/death/<type>.gdshader, so you can open it in the editor and change it, or copy one
## to make a new type (and add the name and the seconds it takes to TYPES). Every shader has these uniforms, set by the game:
##   progress  0 to 1 through the death        body  where the sprite is in the texture (left, top, right, bottom, as uv)
##   wind      which way dust and smoke go (away from the player, a little up). Only some shaders use body and wind.
##
##   fade       fades out
##   red_wipe   flashes pure red, then fades away from the feet up to the head
##   dust       turns one solid color, then is blown away like a plume of dust
##   burn       burns away in a noisy pattern with a glowing edge
##   implode    flashes white, squashes flat into a line and the line shrinks to nothing
##   pixelate   breaks into bigger and bigger blocks that vanish one by one
##   glitch     slices slide sideways, the colors split and the slices flicker out
##   soul       turns pale and ghostly and floats up
##
## Which enemy dies how is in foe.gd (DEATH).

const DIR := "res://shaders/death/"
## The death types and how many seconds each takes at normal animation speed.
const TYPES := {"fade": 0.8, "red_wipe": 1.3, "dust": 1.6, "burn": 1.2, "implode": 0.9, "pixelate": 1.0, "glitch": 1.1, "soul": 1.6}
const DEFAULT := "fade"

## The empty room added around the sprite so dust and smoke have somewhere to go (texture pixels).
const PAD_X := 32
const PAD_TOP := 48
const PAD_BOTTOM := 16

## Set this to a type name to see it on every enemy that dies, whatever foe.gd says (testing): DeathFx.preview = "dust".
static var preview := ""


## The type to play: the preview if there is one, else the one asked for, else the default.
static func pick(type: String) -> String:
	if preview != "" and TYPES.has(preview):
		return preview
	return type if TYPES.has(type) else DEFAULT


static func seconds(type: String) -> float:
	return float(TYPES.get(type, TYPES[DEFAULT]))


static func path(type: String) -> String:
	return DIR + type + ".gdshader"


## The shader of a type, or null if the file is missing.
static func shader(type: String) -> Shader:
	var p := path(type)
	if not ResourceLoader.exists(p):
		push_warning("No death shader at %s" % p)
		return null
	var res = load(p)
	return res if res is Shader else null


## The frame the enemy shows now as a texture of its own (a shader needs uv 0..1 across the sprite, which a piece of the sprite
## sheet is not) with empty room around it. tex null: a white block of size rect.size, like the enemy without art. Returns {} when
## the frame cannot be read (a compressed sheet). Otherwise {tex, size (of the new texture), src (the frame's size), body (as uv)}.
static func snapshot(tex: Texture2D, rect: Rect2) -> Dictionary:
	var img: Image = null
	if tex != null:
		img = tex.get_image()
		if img == null:
			return {}
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
	else:
		img = Image.create(maxi(1, int(rect.size.x)), maxi(1, int(rect.size.y)), false, Image.FORMAT_RGBA8)
		img.fill(Color.WHITE)
	var w := img.get_width()
	var h := img.get_height()
	var big := Image.create(w + 2 * PAD_X, h + PAD_TOP + PAD_BOTTOM, false, Image.FORMAT_RGBA8)
	big.fill(Color(0.0, 0.0, 0.0, 0.0))
	big.blit_rect(img, Rect2i(0, 0, w, h), Vector2i(PAD_X, PAD_TOP))
	var bw := float(big.get_width())
	var bh := float(big.get_height())
	return {
		"tex": ImageTexture.create_from_image(big),
		"size": Vector2(bw, bh),
		"src": Vector2(float(w), float(h)),
		"body": Vector4(PAD_X / bw, PAD_TOP / bh, (PAD_X + w) / bw, (PAD_TOP + h) / bh),
	}
