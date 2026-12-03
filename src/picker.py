"""Add Stormfield's scene navigation and location-specific text to a full scene page."""
from html import escape

SCENES = {
    'kansas': ('Central Kansas', 'Prairie supercell', '38.36° N', '98.76° W', '#b8e2c2', 'the Kansas plains'),
    'colorado': ('Colorado High Plains', 'Sunset rope tornado', '39.28° N', '103.34° W', '#e6b98e', 'a Colorado ranch road at sunset'),
    'florida': ('Florida Keys', 'Coastal waterspout', '24.73° N', '81.05° W', '#98d8d6', 'a mangrove shore in the Florida Keys'),
    'oklahoma': ('Oklahoma wheat country', 'Blue-hour wedge', '36.42° N', '98.08° W', '#b5c1ee', 'Oklahoma wheat country from a farmhouse porch'),
}

ICONS = {
    'kansas': '<path d="M3 6c4-2 12-2 18 0M5 9c4 1 9 1 13-.5M8 12.2c2.8.6 5.6.2 8-1M10 15c1.8.2 3.2-.3 4.5-1M11 18l2-1m-2.5 4 1.5-1"/>',
    'colorado': '<path d="M3 5c4.5-1.4 11-.8 15.4 1.5-4.4.8-6.2 2.2-6.2 4.4 0 1.9 3.3 2.4 3.2 4.3-.1 1.6-2 2.9-2.5 5M5.7 8c2.1-.4 3.3-.4 5.2 0"/>',
    'florida': '<path d="M3.4 5.7C6.9 4 15.5 4 20.6 6c-5.6 1.9-7.4 3.6-7.7 6.8l-.6 4.4M3 19.2c1.8 1.4 4.2 1.4 6 0 1.8 1.4 4.2 1.4 6 0 1.8 1.4 4.2 1.4 6 0"/>',
    'oklahoma': '<path d="M3 6c5-1.2 12-1.1 18 0M4.7 8.8l4.1 8.7h4.1l5.7-9.1M17.9 12.8l-2 3.9h2.2l-2 4.2"/>',
}

CSS = """
.header-actions { display: flex; align-items: center; gap: 22px; }
#sceneButton { min-height: 44px; padding: 0 15px; border: 1px solid var(--line); border-radius: 8px; gap: 9px; }
#sceneButton[aria-expanded="true"], #sceneButton:hover { border-color: #6c8071; background: #1d2821; }
.scene-picker { box-sizing: border-box; width: min(430px, calc(100vw - 28px)); max-height: calc(100dvh - 36px); padding: 20px; overflow-y: auto; border: 1px solid #465249; border-radius: 14px; background: #19201c; color: var(--ink); box-shadow: 0 16px 80px #0009; }
.scene-picker::backdrop { background: #08100cc9; }
.scene-picker-head { display: flex; justify-content: space-between; align-items: center; gap: 14px; margin-bottom: 10px; }
.scene-picker h2 { font-size: 21px; line-height: 1.2; letter-spacing: -.5px; font-weight: 570; margin: 0; }
#closeScenes { width: 44px; height: 44px; }
.scene-list { display: grid; gap: 6px; }
.scene-link { display: flex; align-items: center; gap: 13px; min-height: 64px; padding: 8px 12px; color: var(--ink); text-decoration: none; border: 1px solid transparent; border-radius: 8px; }
.scene-link:hover { background: #26302a; }
.scene-link:focus-visible { outline: 2px solid var(--scene-accent); outline-offset: -2px; }
.scene-link[aria-current="page"] { background: #252f28; border-color: #465348; }
.scene-glyph { display: grid; place-items: center; flex: none; width: 38px; height: 38px; border: 1px solid #465348; border-radius: 8px; color: var(--scene-accent); }
.scene-glyph svg { width: 25px; height: 25px; }
.scene-preview { width: 82px; height: 52px; position: relative; overflow: hidden; }
.scene-preview img { width: 100%; height: 100%; object-fit: cover; position: absolute; inset: 0; }
.scene-text { display: grid; gap: 3px; }
.scene-text strong { font-size: 15px; font-weight: 560; }
.scene-text small { font-size: 13px; color: #b1bcb4; }
.scene-check { margin-left: auto; color: var(--scene-accent); }
@media(max-width:660px) {
  .header-actions > .state { display: none; }
  #sceneButton { padding: 0 12px; }
  .scene-picker { padding: 14px; }
}
"""

SCRIPT = """
const scenePicker = $('scenePicker');
const sceneButton = $('sceneButton');
sceneButton.addEventListener('click', () => {
  for (const image of scenePicker.querySelectorAll('img[data-preview]')) {
    image.src = image.dataset.preview;
    image.removeAttribute('data-preview');
  }
  scenePicker.showModal();
  sceneButton.setAttribute('aria-expanded','true');
  scenePicker.querySelector('[aria-current="page"]').focus({preventScroll:true});
});
$('closeScenes').addEventListener('click', () => scenePicker.close());
scenePicker.addEventListener('click', event => {
  if (event.target !== scenePicker) return;
  const rect = scenePicker.getBoundingClientRect();
  if (event.clientX < rect.left || event.clientX > rect.right ||
      event.clientY < rect.top || event.clientY > rect.bottom) scenePicker.close();
});
// Let the native dialog handle Escape and Tab while the scene shortcuts are inactive.
scenePicker.addEventListener('keydown', event => event.stopPropagation());
scenePicker.addEventListener('close', () => {
  sceneButton.setAttribute('aria-expanded','false');
  sceneButton.focus({preventScroll:true});
});
window.addEventListener('pageshow', e => {
  if (e.persisted && scenePicker.open) scenePicker.close();
});
"""

def decorate(html, key):
    place, title, lat, lon, accent, location = SCENES[key]
    html = html.replace('Stormfield — Kansas Supercell', f'Stormfield — {title}')
    html = html.replace('CENTRAL KANSAS</div><h1>Prairie supercell', f'{place.upper()}</div><h1>{title}')
    html = html.replace('38.36° N &nbsp; 98.76° W', f'{lat} &nbsp; {lon}')
    html = html.replace('360 degree view of the Kansas plains', f'360 degree view of {location}')
    html = html.replace('--mint:#b8e2c2;', f'--mint:{accent};', 1)
    # Use the wind seen at the observer's location, outside the vortex.
    wind = {
        'kansas': ('SW', 23), 'colorado': ('SW', 19),
        'florida': ('SE', 15), 'oklahoma': ('S', 28),
    }[key]
    html = html.replace('SW 24 mph</span>', f'{wind[0]} {wind[1]} mph</span>')
    html = html.replace("write('wind','SW '+Math.round(23+", f"write('wind','{wind[0]} '+Math.round({wind[1]}+")
    html = html.replace('</style>', CSS + '</style>', 1)
    scenes_icon = '<svg class="icon" aria-hidden="true" viewBox="0 0 24 24"><rect x="3" y="4" width="18" height="16" rx="2"/><path d="m4 16 5-5 4 3.5 3-2.5 4.5 3.7"/><circle cx="16.5" cy="8.4" r="1.4"/></svg>'
    button = f'<button type="button" id="sceneButton" aria-haspopup="dialog" aria-controls="scenePicker" aria-expanded="false">{scenes_icon}Scenes</button>'
    html = html.replace('<div class="state"><i class="dot">', '<div class="header-actions"><div class="state"><i class="dot">', 1)
    html = html.replace('</header>', button + '</div></header>', 1)
    items = []
    site_root = './' if key == 'kansas' else '../'
    for slug, (district, heading, _, _, color, _) in SCENES.items():
        url = site_root if slug == 'kansas' else f'{site_root}{slug}/'
        current = ' aria-current="page"' if slug == key else ''
        check = '<svg class="icon scene-check" aria-hidden="true" viewBox="0 0 24 24"><path d="m5 12 4.5 4.5L19 7"/></svg>' if current else ''
        items.append(f'<a class="scene-link" href="{url}" style="--scene-accent:{color}"{current}><span class="scene-glyph scene-preview"><svg class="icon" aria-hidden="true" viewBox="0 0 24 24">{ICONS[slug]}</svg><img data-preview="{site_root}previews/{slug}.webp" alt="" width="164" height="104" decoding="async"></span><span class="scene-text"><strong>{escape(heading)}</strong><small>{escape(district)}</small></span>{check}</a>')
    close = '<button id="closeScenes" type="button" aria-label="Close scene picker"><svg class="icon" aria-hidden="true" viewBox="0 0 24 24"><path d="m6 6 12 12M18 6 6 18"/></svg></button>'
    dialog = f'<dialog id="scenePicker" class="scene-picker" aria-labelledby="scenePickerTitle"><div class="scene-picker-head"><h2 id="scenePickerTitle">Scenes</h2>{close}</div><nav class="scene-list" aria-label="Storm scenes">{"".join(items)}</nav></dialog>'
    html = html.replace('</footer>', '</footer>\n' + dialog, 1)
    html = html.replace("const $=id=>document.getElementById(id);", "const $=id=>document.getElementById(id);\n" + SCRIPT, 1)
    return html
