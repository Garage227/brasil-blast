// Texture lookup shared by the world, cockpit and retro surfaces.
// bb_smooth 1 (Alto/Médio pictures): plain filtered sampling, smooth like a late-90s 3D card.
// bb_smooth 0 (Clássico): snap to texel centres so every texel reads as a crisp square, with the
// original derivatives so mip selection stays stable across texel borders.
global uniform float bb_smooth;

vec4 bb_tex(sampler2D s, vec2 uv) {
	if (bb_smooth > 0.5) {
		return texture(s, uv);
	}
	vec2 sz = vec2(textureSize(s, 0));
	vec2 snapped = (floor(uv * sz) + 0.5) / sz;
	return textureGrad(s, snapped, dFdx(uv), dFdy(uv));
}
