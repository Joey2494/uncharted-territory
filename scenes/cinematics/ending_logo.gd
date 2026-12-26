extends RefCounted
## Original cut strokes, normalized to equal 104 x 108 bounds and a shared baseline.
## Character gaps are 10 units; the central seal retains its own space. No font dependency.
## The middle seal echoes the broken rings and three lamps of the night heart.
const MARK := """<svg xmlns="http://www.w3.org/2000/svg" width="680" height="158" viewBox="0 0 680 158">
<g fill="#ffffff">
<g transform="translate(60,24) scale(0.92857143,0.99082569) translate(0,-2)">
<path d="M13 22L24 25H79L87 18L98 30L19 32Z M3 45L16 48H87L96 40L108 53L10 56Z"/>
<path d="M47 2L63 8L60 14V92L55 111L48 99L49 14Z M47 51L56 54Q39 85 0 98L20 81L15 82Q36 67 47 51Z M59 52L76 69L73 63Q91 80 112 83L98 94Q76 85 59 58Z"/>
</g>
<g transform="translate(174,24) scale(0.94545455,0.97297297) translate(-2,-5)">
<!-- 至: upper bar, angular enclosure, and lower earth strokes. -->
<path d="M8 10L20 13H85L94 5L108 19L12 23Z"/>
<path d="M43 21L59 25L54 32L30 52L78 48L68 36L77 32L104 56L96 67L86 57L17 66L9 55L21 51Z"/>
<path d="M47 62L63 65L59 73V97H47Z"/>
<path d="M17 77L30 80H78L86 73L101 87L21 91Z"/>
<path d="M2 102L17 105H91L100 97L112 111L6 116Z"/>
</g>
<g transform="translate(402,24) scale(0.94545455,1.00934579) translate(-1,-1)">
<path d="M43 1L62 11L57 27L48 20Z M9 31L24 34H80L88 26L103 38L93 41L73 58L75 53L42 78L32 78L77 41L15 43Z"/>
<path d="M1 92L13 96L29 79Q35 72 48 80Q68 92 111 86L98 99L79 98L86 102Q66 102 45 89Q35 82 30 90L15 108Z"/>
</g>
<g transform="translate(516,24) scale(0.92035398,1)">
<path d="M12 11L26 16L23 22V78L14 83L15 22Z M0 41L25 39L31 33L37 44L3 48Z M1 81L37 68L30 78L7 93Z"/>
<path d="M60 0L74 6L70 16H60Z M34 15H90L97 9L106 20L37 22Z M44 21L56 24L57 37H51Z M80 20L93 23L80 38H74Z M29 36H97L103 30L112 41L32 43Z"/>
<path fill-rule="evenodd" d="M39 44L49 48H87L94 43L102 50L99 77L90 81L89 77H49L41 81Z M50 53V59H89V53Z M50 64V71H89V64Z"/>
<path d="M54 76L66 78Q60 105 24 108Q51 97 54 76Z M72 75H82V93Q83 98 99 95L106 79L108 94L113 100Q105 107 83 105Q72 104 72 96Z"/>
</g>
<path d="M340 4L346 19L340 27L334 19Z M340 151L334 139L340 128L346 139Z M309 80L340 32L371 80L340 121Z" fill="#76542a"/>
<path d="M340 41L355 74L348 94L340 110L325 79L329 65L337 78Z" fill="#ffce78"/>
<path d="M340 54L348 76L339 96L335 80Z" fill="#fffcee"/>
<g fill="none" stroke="white" stroke-width="3">
<path d="M330 29A49 49 0 0 0 330 125M350 29A49 49 0 0 1 350 125M327 42A37 37 0 0 0 327 112M353 42A37 37 0 0 1 353 112"/>
<path d="M21 78H51M629 78H659M99 143H304L321 137M359 137L376 143H581" stroke-width="1.8"/>
</g>
<path d="M5 78L20 73L29 78L20 83Z M675 78L660 73L651 78L660 83Z M284 77L291 68L298 77L291 86Z M396 77L389 68L382 77L389 86Z"/>
</g></svg>"""

static func texture() -> ImageTexture:
	var image:=Image.new()
	var result:=image.load_svg_from_string(MARK,3.)
	assert(result==OK)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
