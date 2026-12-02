// vanta-crafting page: a bench's recipes and the skill check. The server sends what to show and checks every
// craft again; this page only says which recipe (by number) and how many.
(() => {
    const IN_GAME = typeof window.GetParentResourceName === 'function';
    const $ = (id) => document.getElementById(id);
    const esc = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
    const num = (n) => (Number.isFinite(Number(n)) ? Number(n) : 0);
    const post = (name, data) => IN_GAME
        ? fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}) }).then((r) => r.json()).catch(() => ({}))
        : Promise.resolve(console.log('[preview]', name, data));

    // ── bench menu ────────────────────────────────────────────────────────────
    let bench = null;

    function recipeHtml(r) {
        const img = r.image && /^[\w.-]+$/.test(r.image) ? `<img src="${esc(bench.imagePath + r.image)}" alt="">` : '';
        const needs = (r.ingredients || []).map((i) => `<span class="${num(i.have) < num(i.amount) ? 'is-short' : ''}">${num(i.amount)}× ${esc(i.label)} <small>(${num(i.have)})</small></span>`).join('');
        const act = r.locked
            ? ''
            : `<div class="recipe__act">
                   <input class="v-input" type="number" min="1" max="${num(bench.maxAmount)}" value="1" data-amount="${num(r.index)}">
                   <button type="button" class="v-btn v-btn--primary" data-craft="${num(r.index)}" ${r.can ? '' : 'disabled'}>Craft</button>
               </div>`;
        return `
            <article class="recipe ${r.locked ? 'is-locked' : ''}">
                <div class="recipe__art">${img}</div>
                <div>
                    <div class="recipe__name">${esc(r.label)}${num(r.makes) > 1 ? ` ×${num(r.makes)}` : ''}</div>
                    <div class="recipe__needs">${needs}</div>
                    ${r.locked ? `<div class="recipe__lock">Needs ${num(r.xpRequired)} reputation</div>` : ''}
                </div>
                ${act}
            </article>`;
    }

    function open(data) {
        bench = data;
        $('title').textContent = data.title || 'Workbench';
        $('rep').textContent = `${num(data.rep)} rep`;
        const list = (data.recipes || []).slice().sort((a, b) => (a.locked - b.locked) || (b.can - a.can));
        $('recipes').innerHTML = list.map(recipeHtml).join('') || '<p class="page__empty">Nothing to craft here.</p>';
        $('page').classList.remove('is-hidden');
    }

    function close() {
        $('page').classList.add('is-hidden');
        bench = null;
    }

    $('recipes').addEventListener('click', (e) => {
        const b = e.target.closest('[data-craft]');
        if (!b || !bench) return;
        const index = num(b.dataset.craft);
        const input = $('recipes').querySelector(`[data-amount="${index}"]`);
        const amount = Math.max(1, Math.min(num(bench.maxAmount), Math.floor(num(input && input.value))));
        post('craft', { id: bench.id, index, amount });
        close();
    });
    document.querySelector('[data-close]').addEventListener('click', () => { close(); post('close'); });

    // ── skill check (the same one as vanta-vehiclekeys) ───────────────────────
    const LEVELS = { easy: { rounds: 2, zone: 22, speed: 0.9 }, medium: { rounds: 3, zone: 16, speed: 1.15 }, hard: { rounds: 4, zone: 11, speed: 1.45 } };
    let skill = null;

    function newRound() {
        const s = skill;
        s.zoneStart = 15 + Math.random() * (80 - s.level.zone);
        $('skillZone').style.left = `${s.zoneStart}%`;
        $('skillZone').style.width = `${s.level.zone}%`;
        $('skillCount').textContent = `${s.done + 1} / ${s.level.rounds}`;
        $('skill').classList.remove('is-hit', 'is-miss');
    }

    function tick(t) {
        if (!skill) return;
        if (skill.last == null) skill.last = t;
        const dt = (t - skill.last) / 1000;
        skill.last = t;
        skill.pos += skill.dir * skill.level.speed * 100 * dt;
        if (skill.pos >= 100) { skill.pos = 100; skill.dir = -1; }
        if (skill.pos <= 0) { skill.pos = 0; skill.dir = 1; }
        $('skillNeedle').style.left = `${skill.pos}%`;
        skill.frame = requestAnimationFrame(tick);
    }

    function startSkill(difficulty) {
        const level = LEVELS[difficulty] || LEVELS.easy;
        skill = { level, done: 0, pos: 0, dir: 1, last: null, locked: false };
        newRound();
        $('skill').classList.remove('is-hidden');
        skill.frame = requestAnimationFrame(tick);
    }

    function endSkill(success) {
        if (!skill) return;
        cancelAnimationFrame(skill.frame);
        skill = null;
        setTimeout(() => $('skill').classList.add('is-hidden'), 250);
        post('skillDone', { success });
    }

    function press() {
        const s = skill;
        if (!s || s.locked) return;
        const hit = s.pos >= s.zoneStart && s.pos <= s.zoneStart + s.level.zone;
        $('skill').classList.add(hit ? 'is-hit' : 'is-miss');
        s.locked = true;
        if (!hit) return setTimeout(() => endSkill(false), 300);
        s.done += 1;
        if (s.done >= s.level.rounds) return setTimeout(() => endSkill(true), 300);
        setTimeout(() => { if (skill === s) { s.locked = false; newRound(); } }, 300);
    }

    window.addEventListener('keydown', (e) => {
        if (skill) {
            if (e.key === 'Escape') { e.preventDefault(); return endSkill(false); }
            if (e.key === 'e' || e.key === 'E' || e.key === ' ') { e.preventDefault(); if (!e.repeat) press(); }
            return;
        }
        if (e.key === 'Escape' && bench) { close(); post('close'); }
    });

    window.addEventListener('message', (e) => {
        const m = e.data || {};
        if (m.action === 'open' && m.data) open(m.data);
        else if (m.action === 'close') close();
        else if (m.action === 'skill') startSkill(m.data && m.data.difficulty);
    });

    if (IN_GAME) {
        post('vantaAccent').then((d) => { if (d && /^#[0-9a-f]{3,8}$/i.test(d.accent || '')) document.documentElement.style.setProperty('--v-accent', d.accent); });
    }

    // ── browser preview: sample data (?skill for the skill check) ─────────────
    if (!IN_GAME) {
        document.body.style.background = 'linear-gradient(180deg, #4b5563, #1f2937)';
        if (location.search === '?skill') {
            startSkill('easy');
        } else {
            window.postMessage({ action: 'open', data: {
                id: 3, title: 'Workbench', rep: 120, maxAmount: 10, imagePath: '',
                recipes: [
                    { index: 1, label: 'Lockpick', makes: 1, xpRequired: 0, locked: false, can: true, ingredients: [{ label: 'Metal Scrap', amount: 22, have: 80 }, { label: 'Plastic', amount: 32, have: 40 }] },
                    { index: 2, label: 'Screwdriver Set', makes: 1, xpRequired: 0, locked: false, can: false, ingredients: [{ label: 'Metal Scrap', amount: 30, have: 80 }, { label: '<b>Plastic</b>', amount: 42, have: 40 }] },
                    { index: 6, label: 'Handcuffs', makes: 1, xpRequired: 160, locked: true, can: false, ingredients: [{ label: 'Steel', amount: 24, have: 0 }] },
                ],
            } }, '*');
        }
    }
})();
