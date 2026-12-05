// Every render job. Board sprites share one scale: 128 px per tile, camera
// 58° down, the tile centre at 50% / 72% of the image (DESIGN_LANGUAGE §7).
// So a 256 sprite is drawn 2 tiles wide, a 128 sprite 1 tile wide, and the
// 256×128 snow mound 2 tiles wide, each centred on its tile.
const DIR_YAW = [Math.PI / 2, 0, -Math.PI / 2, Math.PI]; // 0 up, 1 right, 2 down, 3 left
const PARTS = ['harness', 'paint', 'bag'];
const board = (name, w, h, objects, extra = {}) => ({ name, w, h, ss: 3, elev: 58, ppt: 128, anchor: [0.5, 0.72], objects, ...extra });

export const jobs = [];
for (const who of ['pip', 'juno']) {
  for (let d = 0; d < 4; d++) {
    jobs.push(board(`sled_${who}_${d}`, 256, 256, [{ kind: 'team', who, yaw: DIR_YAW[d] }], { parts: PARTS }));
  }
}
for (const n of [1, 2, 3]) jobs.push(board(`igloo_${n}`, 256, 256, [{ kind: 'igloo', n }]));
for (const v of ['a', 'b', 'c']) jobs.push(board(`rock_${v}`, 256, 256, [{ kind: 'rock', v }]));
jobs.push(board('block', 256, 256, [{ kind: 'block' }]));
for (const n of [1, 2, 3]) jobs.push(board(`parcel_${n}`, 128, 128, [{ kind: 'parcel', n }], { ss: 4 }));
jobs.push(board('snow_mound', 256, 128, [{ kind: 'mound' }], { shadow: 0.18 }));

// Kennel turntable: 512×512, a lower 40° camera to show the dog's face,
// 330 px per tile. Angle 0 faces lower right (three-quarter front); each
// next angle turns the team 45° to its left.
for (let a = 0; a < 8; a++) {
  jobs.push({
    name: `pip_turntable_${a}`, w: 512, h: 512, ss: 2, elev: 40, ppt: 330, anchor: [0.5, 0.66],
    objects: [{ kind: 'team', who: 'pip', yaw: -Math.PI / 4 + a * Math.PI / 4 }], parts: PARTS,
  });
}

// Route art dioramas (composited onto sea / aurora by make_art.py).
for (let n = 1; n <= 5; n++) {
  jobs.push({
    name: `route_${n}`, w: 1080, h: 1080, ss: 2, elev: 58, ppt: 150, anchor: [0.5, 0.52],
    objects: [{ kind: 'route', n }], night: n === 5, shadow: 0.35, groundY: -0.12,
  });
}

// Launcher icon foreground (tool/make_store_art.py adds the glow and sea).
jobs.push({ name: 'icon_fg', w: 1024, h: 1024, ss: 2, elev: 50, ppt: 300, anchor: [0.5, 0.55], objects: [{ kind: 'icon' }], shadow: 0 });
