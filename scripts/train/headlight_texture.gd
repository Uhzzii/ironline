extends RefCounted
class_name HeadlightTexture

## Builds a soft cone-shaped texture for headlight PointLight2Ds. Godot has
## no built-in conical gradient (GradientTexture2D only does linear/radial,
## which is why the first attempt at this came out oval), so the cone is
## rasterized by hand into an Image once at startup.
##
## The apex sits at the texture's horizontal center — that's where the
## PointLight2D node's position lands, since Godot centers a light's texture
## on the node by default. The left half stays fully transparent padding;
## the cone opens into the right half, pointing along local +X (forward).

static func generate(width: int, height: int, half_angle: float = 0.4) -> ImageTexture:
	var img := Image.create(width, height, false, Image.FORMAT_RGBA8)
	var apex_x := width * 0.5
	var center_y := height * 0.5
	var cone_length := width - apex_x

	for x in width:
		if x < apex_x:
			for y in height:
				img.set_pixel(x, y, Color(1, 1, 1, 0))
			continue
		var dx := (x - apex_x) / cone_length  # 0 at apex, 1 at far edge
		var max_half_width := maxf(dx * half_angle, 0.02)
		var dist_fade := 1.0 - smoothstep(0.0, 1.0, dx)
		for y in height:
			var dy := (y - center_y) / height
			var edge := absf(dy) / max_half_width
			var alpha := 0.0
			if edge < 1.0:
				alpha = (1.0 - smoothstep(0.55, 1.0, edge)) * dist_fade
			img.set_pixel(x, y, Color(1, 1, 1, alpha))

	return ImageTexture.create_from_image(img)
