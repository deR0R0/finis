/**
 * Scatters a few deterministic stars into `container`; some twinkle via CSS.
 * @param {HTMLElement} container
 * @param {{ count?: number, seed?: number, twinkleRatio?: number }} [options]
 */
export function mountStarfield(container, { count = 40, seed = 0xf1a15eed, twinkleRatio = 0.3 } = {}) {
  const random = mulberry32(seed);
  const fragment = document.createDocumentFragment();
  for (let index = 0; index < count; index += 1) {
    const star = document.createElement('span');
    star.className = random() < twinkleRatio ? 'star twinkle' : 'star';
    const size = random() < 0.85 ? 1 : 2;
    star.style.cssText = [
      `left:${(random() * 100).toFixed(2)}%`,
      `top:${(random() * 100).toFixed(2)}%`,
      `width:${size}px`,
      `height:${size}px`,
      `--brightness:${(0.25 + random() * 0.6).toFixed(2)}`,
      `--delay:${(-random() * 6).toFixed(2)}s`,
      `--duration:${(3 + random() * 4).toFixed(2)}s`,
    ].join(';');
    fragment.append(star);
  }
  container.replaceChildren(fragment);
}

/** @param {number} seed */
function mulberry32(seed) {
  let state = seed >>> 0;
  return () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let t = state;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
