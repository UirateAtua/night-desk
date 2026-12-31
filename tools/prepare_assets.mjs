// Makes the game's copies of the models in assets/: fewer triangles, small
// textures. The originals are not touched (and Godot ignores that folder).
//   npm i @gltf-transform/core @gltf-transform/functions @gltf-transform/extensions meshoptimizer sharp
//   node tools/prepare_assets.mjs
import {NodeIO} from '@gltf-transform/core';
import {ALL_EXTENSIONS} from '@gltf-transform/extensions';
import {dedup, prune, weld, simplify, metalRough, textureCompress, flatten, join} from '@gltf-transform/functions';
import {MeshoptSimplifier} from 'meshoptimizer';
import sharp from 'sharp';

// game name: [file in assets/, triangle budget, merge meshes]
const MODELS = {
  car: ['car', 1600, true], ranger: ['ford_ranger_offroad', 14000, true], humvee: ['low_poly_humvee_vehicle', 1600, true],
  cave_piece: ['cave', 7000, false], dweller: ['cave_dweller_reimagined', 1000, false], sky_cave: ['cave_on_an_alien_planet_skybox', 1000, false],
  creature: ['creature', 10400, false], massif: ['cube_and_cave', 12000, true], maze: ['random_walker_cave_maze', 12000, true],
  headlamp: ['duracell_headlamp', 1200, true], bones: ['free_game-ready_realistic_bones_pack_low_poly', 2900, false],
  icicle: ['icicle', 700, true], icicle_b: ['icicle_01', 800, true], icicle_c: ['icicle_01_baked', 800, true],
  body: ['lieutenant_kelly_-_low_poly__psx_style', 5500, false], puddle: ['low_poly_model_for_water_puddles', 1500, false],
  modular: ['modular_caves', 14000, false], mountain_a: ['mountain_terrain', 5000, true], mountain_b: ['mountainglb', 5000, true],
  mountain_c: ['snowy_mountain_-_terrain', 5000, true], handprint: ['psx_bloody_hand', 2, false], medkit: ['psx_medkit', 140, true],
  rope_coil: ['repeatable_game_ready_rope_segment', 2500, true], snowtree: ['snowtree', 2500, true],
};

// Merges all points that fall in one cell of a grid and drops the flat triangles.
function cluster(doc, cells) {
  for (const p of doc.getRoot().listMeshes().flatMap(m => m.listPrimitives())) {
    const pos = p.getAttribute('POSITION');
    const lo = pos.getMin([]), hi = pos.getMax([]);
    const size = Math.max(hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]) / cells || 1;
    const first = new Map(), to = [], v = [];
    for (let i = 0; i < pos.getCount(); i++) {
      const key = pos.getElement(i, v).map((x, k) => Math.round((x - lo[k]) / size)).join();
      if (!first.has(key)) first.set(key, i);
      to.push(first.get(key));
    }
    const old = p.getIndices().getArray(), out = [];
    for (let i = 0; i < old.length; i += 3) {
      const [a, b, c] = [to[old[i]], to[old[i + 1]], to[old[i + 2]]];
      if (a !== b && b !== c && a !== c) out.push(a, b, c);
    }
    p.getIndices().setArray(new Uint32Array(out));
  }
}

await MeshoptSimplifier.ready;
const io = new NodeIO().registerExtensions(ALL_EXTENSIONS);
const count = doc => doc.getRoot().listMeshes().flatMap(m => m.listPrimitives())
  .reduce((n, p) => n + (p.getIndices() ?? p.getAttribute('POSITION')).getCount() / 3, 0);

for (const [name, [file, budget, merge]] of Object.entries(MODELS)) {
  const doc = await io.read(`assets/${file}.glb`);
  await doc.transform(dedup(), metalRough());
  if (merge) await doc.transform(flatten(), join());
  // Hard-edge normals stop neighbours being joined; Godot makes new ones.
  if (count(doc) > budget) {
    for (const p of doc.getRoot().listMeshes().flatMap(m => m.listPrimitives())) {
      for (const extra of ['NORMAL', 'TANGENT', 'TEXCOORD_1', 'COLOR_0']) p.setAttribute(extra, null);
    }
  }
  await doc.transform(weld());
  const before = count(doc);
  if (before > budget) await doc.transform(simplify({simplifier: MeshoptSimplifier, ratio: budget / before, error: 0.08}));
  // Too broken up to collapse edges: snap points to a coarser and coarser grid.
  for (let cells = 160; count(doc) > budget * 1.5 && cells >= 6; cells = Math.floor(cells * 0.8)) {
    cluster(doc, cells);
  }
  await doc.transform(prune(), textureCompress({encoder: sharp, targetFormat: 'png', resize: [256, 256]}));
  await io.write(`models/rescue/${name}.glb`, doc);
  console.log(name, Math.round(before), '->', Math.round(count(doc)));
}
