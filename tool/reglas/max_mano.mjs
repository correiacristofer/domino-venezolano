// Most points a single mano can score: the pips left in the hands of the
// losing pareja, over EVERY deal and EVERY legal sequence of plays of a
// double-six set with 4 players holding 7 fichas each. Game.maxManoPoints in
// lib/models/game.dart comes from here.
//
//   node tool/reglas/max_mano.mjs            # both cases
//   node tool/reglas/max_mano.mjs domina     # someone domina: 112, ~6 s
//   node tool/reglas/max_mano.mjs tranca     # se tranca:      107, ~4 min
//   node tool/reglas/max_mano.mjs tranca 100 # only look above a known bound
//
// Result: 112 when someone domina, 107 when the game se tranca. The app
// takes the larger one, 112, as the limit for a mano.
//
// How it works
// - Seats 0 and 2 are the winning pareja (G, g in the printed line), 1 and 3
//   the losers (R, r). Play goes 0, 1, 2, 3.
// - By symmetry it is enough to try seats 0 and 1 as the one who sale: seat
//   2 starting is seat 0 with the parejas' seats relabelled, and 3 is 1.
// - The deal is lazy: a ficha only gets an owner when it is played. A pass
//   with ends {l, r} forbids that player from holding any ficha with l or r
//   from then on, which is exactly what a pass tells the table.
// - At the end of a mano the fichas nobody played are handed out as well as
//   possible for the losers (assign), respecting each player's forbidden
//   numbers and how many fichas each has left. That is the best deal that is
//   consistent with the plays seen.
// - Branch and bound: upper() caps what the losers could still hold, and
//   any branch that cannot beat the best found so far is cut.
// - In a tranca the pareja with fewer points wins, so a tranca only counts
//   when the losers hold more than the winners.

// Every ficha as [a, b, pips]; 28 of them, indexed 0..27.
const TILES = [];
for (let a = 0; a < 7; a++) {
  for (let b = a; b < 7; b++) TILES.push([a, b, a + b]);
}
const N = TILES.length;
const FULL = (1 << N) - 1;

// Fichas from most to fewest pips, for greedy bounds and assignment.
const BY_PIPS = [...TILES.keys()].sort((x, y) => TILES[y][2] - TILES[x][2]);

// numMask[t]: the numbers (0..6) ficha t carries, as a bitmask.
const numMask = TILES.map(([a, b]) => (1 << a) | (1 << b));

// allowed[F]: fichas that carry none of the numbers in the bitmask F.
const allowed = new Int32Array(128);
for (let F = 0; F < 128; F++) {
  let m = 0;
  for (let t = 0; t < N; t++) if (!(numMask[t] & F)) m |= 1 << t;
  allowed[F] = m;
}

const popcount = (x) => {
  let c = 0;
  while (x) {
    x &= x - 1;
    c++;
  }
  return c;
};

// Fichas still in hand per seat, and the numbers each seat cannot hold.
const cap = [7, 7, 7, 7];
const forbidden = [0, 0, 0, 0];
// Plays so far, for printing the best line.
const line = [];

// Hands out the unplayed fichas to maximise the losers' pips (seats 1 and 3),
// with capacity cap[p] and the numbers forbidden[p] excluded for each seat.
// Small min-cost assignment: each ficha is placed along the best augmenting
// path, which may move already placed fichas to another seat. Returns null
// when no valid deal exists.
function assign(used) {
  const tiles = BY_PIPS.filter((t) => !(used & (1 << t)));
  const owner = new Map();
  const load = [0, 0, 0, 0];
  const gain = (p, t) => (p & 1 ? TILES[t][2] : 0);
  const canHold = (p, t) => allowed[forbidden[p]] & (1 << t);

  for (const t0 of tiles) {
    // Best value reachable at each seat, relaxing reassignments
    // (Bellman-Ford over a 4-seat graph).
    const dist = [-1e9, -1e9, -1e9, -1e9];
    const prev = [null, null, null, null];
    for (let p = 0; p < 4; p++) {
      if (canHold(p, t0)) {
        dist[p] = gain(p, t0);
        prev[p] = { t: t0, from: -1 };
      }
    }
    for (let it = 0; it < 4; it++) {
      for (const [t, p] of owner) {
        for (let q = 0; q < 4; q++) {
          if (q === p || !canHold(q, t) || dist[p] < -1e8) continue;
          const d = dist[p] - gain(p, t) + gain(q, t);
          if (d > dist[q]) {
            dist[q] = d;
            prev[q] = { t, from: p };
          }
        }
      }
    }
    let best = -1;
    for (let p = 0; p < 4; p++) {
      if (load[p] < cap[p] && dist[p] > -1e8 &&
          (best < 0 || dist[p] > dist[best])) {
        best = p;
      }
    }
    if (best < 0) return null;
    load[best]++;
    // Walk the path back, moving each ficha to its new seat.
    for (let p = best, steps = 0; ; steps++) {
      if (steps > 8) return null;
      const { t, from } = prev[p];
      owner.set(t, p);
      if (from < 0) break;
      p = from;
    }
  }

  const pips = [0, 0, 0, 0];
  const hands = [[], [], [], []];
  for (const [t, p] of owner) {
    pips[p] += TILES[t][2];
    hands[p].push(`${TILES[t][0]}-${TILES[t][1]}`);
  }
  return { losers: pips[1] + pips[3], winners: pips[0] + pips[2], hands };
}

// Upper bound on the losers' pips: their remaining slots filled with the
// biggest unplayed fichas they may still hold. -1 when they cannot fill them.
function upper(used) {
  let slots = cap[1] + cap[3];
  let sum = 0;
  const ok = (allowed[forbidden[1]] | allowed[forbidden[3]]) & ~used;
  for (const t of BY_PIPS) {
    if (!slots) break;
    if (ok & (1 << t)) {
      sum += TILES[t][2];
      slots--;
    }
  }
  return slots ? -1 : sum;
}

const best = { domina: { points: -1 }, tranca: { points: -1 } };
let nodes = 0;

function record(kind, used) {
  const deal = assign(used);
  if (!deal) return;
  // In a tranca the pareja holding more points loses.
  if (kind === 'tranca' && deal.losers <= deal.winners) return;
  if (deal.losers > best[kind].points) {
    best[kind] = {
      points: deal.losers,
      winners: deal.winners,
      line: line.join(' '),
      hands: deal.hands,
    };
  }
}

// Seat p is to play on a line with ends l and r (-1 before the salida).
function search(p, l, r, used, kinds) {
  nodes++;
  const bound = upper(used);
  if (bound < 0) return;
  const open = kinds.filter((kind) => bound > best[kind].points);
  if (!open.length) return;

  // Prune deals that cannot exist: a seat without enough fichas it may hold,
  // or an unplayed ficha that no seat with fichas left may hold.
  for (let q = 0; q < 4; q++) {
    if (popcount(allowed[forbidden[q]] & ~used) < cap[q]) return;
  }
  let cover = 0;
  for (let q = 0; q < 4; q++) if (cap[q]) cover |= allowed[forbidden[q]];
  if (FULL & ~used & ~cover) return;

  // Fichas that fit one of the ends (any ficha for the salida).
  const fits = l < 0 ? FULL : FULL & ~allowed[(1 << l) | (1 << r)];
  if (l >= 0 && !(fits & ~used)) {
    // Nothing left that fits anywhere: se trancó.
    if (open.includes('tranca')) record('tranca', used);
    return;
  }
  const next = (p + 1) & 3;

  // Play a ficha, on each end it fits.
  const playable = fits & ~used & allowed[forbidden[p]];
  for (let t = 0; t < N; t++) {
    if (!(playable & (1 << t))) continue;
    const [a, b] = TILES[t];
    const results = l < 0 ? [[a, b]] : [];
    if (l >= 0) {
      if (a === l) results.push([b, r]);
      if (b === l && a !== b) results.push([a, r]);
      if (l !== r) {
        if (a === r) results.push([l, b]);
        if (b === r && a !== b) results.push([l, a]);
      }
    }
    cap[p]--;
    for (const [x, y] of results) {
      line.push(`${'GRgr'[p]}:${a}-${b}`);
      if (cap[p] === 0) {
        // Seat p domina. Only the winners' seats count: the losers
        // dominating is the same case with the parejas swapped.
        if (!(p & 1) && open.includes('domina')) {
          record('domina', used | (1 << t));
        }
      } else {
        search(next, Math.min(x, y), Math.max(x, y), used | (1 << t), open);
      }
      line.pop();
    }
    cap[p]++;
  }

  // Pass, which from now on means seat p holds neither end number.
  if (l >= 0) {
    const old = forbidden[p];
    forbidden[p] |= (1 << l) | (1 << r);
    line.push(`${'GRgr'[p]}:paso`);
    search(next, l, r, used, open);
    line.pop();
    forbidden[p] = old;
  }
}

const start = Date.now();
const kinds = process.argv[2] ? [process.argv[2]] : ['domina', 'tranca'];
for (const kind of kinds) {
  if (!(kind in best)) throw new Error(`Unknown case: ${kind}`);
  // Optional starting bound: only look for manos above it.
  if (process.argv[3]) best[kind].points = Number(process.argv[3]);
  for (const starter of [0, 1]) {
    search(starter, -1, -1, 0, [kind]);
    const seconds = ((Date.now() - start) / 1000).toFixed(0);
    console.log(`${kind}: sale el asiento ${starter}, máximo ` +
        `${best[kind].points}, ${nodes} nodos, ${seconds} s`);
  }
  console.log(JSON.stringify(best[kind], null, 1));
}
