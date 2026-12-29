extends RefCounted
## Original Rastro MX icon set. SVG strokes are rasterized once per HUD,
## keeping the vector artwork self-contained in desktop exports.

const PATHS: Dictionary = {
	"brake": '<path d="M4 4a11 11 0 0 0 0 16M20 4a11 11 0 0 1 0 16"/><circle cx="12" cy="12" r="7"/><path d="M12 8v4m0 3v.1"/>',
	"music": '<path d="M9 17V5l12-2v12M9 9l12-2"/><ellipse cx="5.7" cy="17.5" rx="3.3" ry="2.8"/><ellipse cx="17.7" cy="15.5" rx="3.3" ry="2.8"/>',
	"summit": '<path d="M1 19 9.5 4l4.1 7 2.7-4.5L23 19H1Z"/><path d="m6 10 3 2.2 2.3-2.3M6 19l6-3 1-2 3 1"/>',
	"rain": '<path d="M5 15a4.5 4.5 0 0 1 1-8.9 6 6 0 0 1 11.5 1A4 4 0 1 1 19 15M10 13l-3 6m8-6-4 8m8-4-2 4"/>',
	"flag": '<path d="M4 22V4M4 4c5-5 10 4 17-1v12c-6 5-12-4-17 1Z"/><path fill="#fff" stroke="none" d="M4 4c1.8-1.7 3.5-1.6 5.5-1v4C7.5 6.4 5.8 6.3 4 8ZM15 5c2 .5 4 .1 6-2v4c-2 2.1-4 2.5-6 2Zm-5.5 2L15 9v4l-5.5-2ZM4 12c1.8-1.7 3.5-1.6 5.5-1v4C7.5 14.4 5.8 14.3 4 16Zm11 1c2 .5 4 .1 6-2v4c-2 2.1-4 2.5-6 2Z"/>',
	"arrow": '<path d="M3 12h17m-7-7 7 7-7 7"/>',
	"play": '<path fill="#fff" stroke="none" d="M5 2 22 12 5 22Z"/>',
	"race": '<path d="m2 5 6 7-6 7M11 5l6 7-6 7" stroke-width="3"/>',
	"pause": '<path d="M7.5 4v16m9-16v16" stroke-width="3.8" stroke-linecap="butt"/>',
	"settings": '<path d="M3 6h6m4 0h8M3 12h11m4 0h3M3 18h3m4 0h11"/><circle cx="11" cy="6" r="2"/><circle cx="16" cy="12" r="2"/><circle cx="8" cy="18" r="2"/>',
	"close": '<path d="M5 5l14 14M5 19 19 5"/>',
	"sound": '<path d="M2 9h4l5-5v16l-5-5H2Zm13-1a6 6 0 0 1 0 8m3-11a10 10 0 0 1 0 14"/>',
	"muted": '<path d="M2 9h4l5-5v16l-5-5H2Zm13 0 6 6m-6 0 6-6"/>',
	"compare": '<path d="M9 3H3v18h6m6-18h6v18h-6M12 2v20M8 9l-3 3 3 3m8-6 3 3-3 3"/>',
	"cube": '<path d="m12 2 9 5v10l-9 5-9-5V7ZM3 7l9 5 9-5m-9 5v10M8 4.3l9 5"/>',
	"layers": '<path d="m12 2 10 5-10 5L2 7Zm-10 10 10 5 10-5M2 17l10 5 10-5"/>',
	"refresh": '<path d="M4 4v6h6m-6 0a8.4 8.4 0 1 1 .45 6"/>',
	"pin": '<path d="M20 10c0 6-8 12-8 12S4 16 4 10a8 8 0 0 1 16 0Z"/><circle cx="12" cy="10" r="2.8"/>',
	"trophy": '<path d="M6 3h12v5a6 6 0 1 1-12 0Zm0 2H2v2a5 5 0 0 0 5 5m11-7h4v2a5 5 0 0 1-5 5M12 14v5m-5 2h10m-8 0v-2h6v2"/>',
	"home": '<path d="M2 11 12 3l10 8M5 10v11h5v-7h4v7h5V10"/>',
	"gamepad": '<path d="M8 6h8c4.5 0 5 4 6 10 .65 4-2.1 5-4 3l-3-3H9l-3 3c-2 2-4.8 1-4-3C3 10 3.5 6 8 6Zm0 3v5m-2.5-2.5h5M15 12h.1m2.5-2h.1"/>',
	"keyboard": '<rect x="2" y="5" width="20" height="14" rx="1"/><path d="M6 9h.1M10 9h.1M14 9h.1M18 9h.1M6 12h.1M10 12h.1M14 12h.1M18 12h.1M8 15h8"/>',
	"timer": '<circle cx="12" cy="13.5" r="8.5"/><path d="M12 9v5l3 1m-5-13h4m-2 0v3m7-1 2 2"/>',
	"wheels": '<path d="M9 3 3 7m12-4L9 7m12-4-6 4M9 10l-6 4m12-4-6 4m12-4-6 4M9 17l-6 4m12-4-6 4m12-4-6 4"/>',
	"jump": '<path d="m3 17 12-5v5Zm0-6q12-11 18-3m-1-5 1 5-5 .6"/>',
	"alert": '<path d="M12 3 1 21h22ZM12 10v4m0 3v.4"/>',
	"corner": '<path d="M6 22v-9a5 5 0 0 1 5-5h9M14 2l6 6-6 6" stroke-width="3.4" stroke-linecap="butt"/>',
	"straight": '<path d="M12 22V3M4 11l8-8 8 8" stroke-width="3.4" stroke-linecap="butt"/>',
	"check": '<path d="m4 12 5 5L20 6" stroke-width="2.6"/>',
	"power": '<path d="M12 2v9m-5-6a9 9 0 1 0 10 0"/>',
}

static func build() -> Dictionary:
	var result: Dictionary = {}
	var header: String = '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="#fff" stroke-width="1.85" stroke-linecap="round" stroke-linejoin="round">'
	for id: String in PATHS:
		var image := Image.new()
		if image.load_svg_from_string(header + PATHS[id] + "</svg>", 4.0) != OK:
			push_warning("Ícone de corrida indisponível: " + id)
			continue
		image.generate_mipmaps()
		result[id] = ImageTexture.create_from_image(image)
	return result