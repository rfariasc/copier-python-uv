"use strict";

// A classic script, not a module, so the directive above is what makes it strict
// (Biome's noRedundantUseStrict assumes modules, so it is off in biome.json).

/** @typedef {{text: string}} Greeting what api/greeting returns (server.py: greeting) */

/**
 * An element the page always has; a missing id or the wrong kind is a bug, so it throws.
 * @template {HTMLElement} [T=HTMLElement]
 * @param {string} id
 * @param {{new (): T, prototype: T}} [type]
 * @returns {T}
 */
const $ = (id, type) => {
  const e = document.getElementById(id);
  if (!e || (type && !(e instanceof type))) throw new Error(`missing #${id}`);
  return /** @type {T} */ (e);
};

// Every address is relative to the page, so it works under any base path.
async function greet() {
  const r = await fetch("api/greeting");
  if (!r.ok) throw new Error(`HTTP ${r.status}`);
  const g = /** @type {Greeting} */ (await r.json());
  $("out").textContent = g.text;
}

$("greet", HTMLButtonElement).addEventListener("click", () => {
  greet().catch((e) => {
    $("out").textContent = `Could not say hello: ${e instanceof Error ? e.message : e}`;
  });
});
