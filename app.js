import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const supabase = createClient(
  'https://vkjbbrbtlokkzmottkzh.supabase.co',
  'sb_publishable_MrpKGsckCXoV5Svi_4Dn_w_a57OOUNH'
);
const $ = (id) => document.getElementById(id);
const screens = ['home', 'levels', 'game', 'result', 'settings'];
let player = null, levels = [], currentLevel = null;
let score = 0, birds = 3, targets = 0, startedAt = 0;
let launched = false, dragging = false, won = false, raf = 0, last = 0;
let bird = { x: 150, y: 300, vx: 0, vy: 0, r: 20 };
let blocks = [], targetBodies = [];
const canvas = $('gameCanvas'), ctx = canvas.getContext('2d');

function toast(message) {
  const el = $('toast'); el.textContent = message; el.classList.add('show');
  setTimeout(() => el.classList.remove('show'), 2600);
}
function show(name) {
  screens.forEach((s) => $(s).classList.toggle('hidden', s !== name));
  window.scrollTo({ top: 0, behavior: 'smooth' });
}
function setConnection(ok, message) {
  $('connection').textContent = message;
  $('connection').classList.toggle('offline', !ok);
}
function escapeHtml(value = '') {
  return String(value).replace(/[&<>"']/g, (c) =>
    ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]);
}

async function connectPlayer() {
  try {
    let { data: { session }, error } = await supabase.auth.getSession();
    if (error) throw error;
    if (!session) {
      const result = await supabase.auth.signInAnonymously({ options: { data: { display_name: 'Player' } } });
      if (result.error) throw result.error;
      session = result.data.session;
    }
    player = session.user;
    const { error: initError } = await supabase.rpc('initialize_player', { p_display_name: 'Player' });
    if (initError) throw initError;
    setConnection(true, 'CLOUD SAVE CONNECTED');
    $('welcome').textContent = 'Welcome, Player. Your progress syncs to the cloud.';
    await loadLevels();
  } catch (error) {
    console.error(error);
    setConnection(false, 'SAVE CONNECTION ISSUE');
    $('welcome').textContent = 'Preview mode: cloud saving could not connect.';
    levels = [
      { level_number: 1, name: 'First Flight', difficulty: 'easy', progress: { status: 'unlocked', best_score: 0, stars_earned: 0 } },
      { level_number: 2, name: 'Stack Attack', difficulty: 'medium', progress: { status: 'locked', best_score: 0, stars_earned: 0 } },
      { level_number: 3, name: 'Pigeon Precision', difficulty: 'hard', progress: { status: 'locked', best_score: 0, stars_earned: 0 } }
    ];
    renderLevels();
  }
}
async function loadLevels() {
  const [{ data: catalog, error: e1 }, { data: progress, error: e2 }] = await Promise.all([
    supabase.from('levels').select('*').eq('is_active', true).order('level_number'),
    supabase.from('level_progress').select('level_id,status,best_score,stars_earned').eq('player_id', player.id)
  ]);
  if (e1) throw e1; if (e2) throw e2;
  const byLevel = new Map((progress || []).map((p) => [p.level_id, p]));
  levels = (catalog || []).map((level) => ({
    ...level,
    progress: byLevel.get(level.id) || {
      status: level.level_number === 1 ? 'unlocked' : 'locked', best_score: 0, stars_earned: 0
    }
  }));
  renderLevels();
}
function renderLevels() {
  $('levelCards').innerHTML = levels.map((level) => {
    const p = level.progress, locked = p.status === 'locked';
    const art = level.level_number === 1 ? '🐦' : level.level_number === 2 ? '🧱' : '🎯';
    return `<article class="level-card ${locked ? 'locked' : ''}">
      <div class="level-art">${art}</div><h3>${level.level_number}. ${escapeHtml(level.name)}</h3>
      <p>${escapeHtml(level.difficulty)} challenge</p>
      <div class="level-meta"><span>${locked ? '🔒 LOCKED' : p.status === 'completed' ? '✅ COMPLETED' : '▶ READY'}</span>
      <span>⭐ ${p.stars_earned || 0}/3</span></div><p>Best score: ${p.best_score || 0}</p>
      <button class="${locked ? 'ghost' : 'primary'}" ${locked ? 'disabled' : ''} data-level="${level.level_number}">${locked ? 'Locked' : 'Play level'}</button>
    </article>`;
  }).join('');
  document.querySelectorAll('[data-level]').forEach((button) =>
    button.addEventListener('click', () => startLevel(Number(button.dataset.level))));
}
function startLevel(number) {
  currentLevel = levels.find((level) => level.level_number === number);
  if (!currentLevel) return;
  score = 0; birds = 3; targets = 0; won = false; startedAt = Date.now();
  $('score').textContent = score; $('birdsLeft').textContent = birds;
  $('levelEyebrow').textContent = `LEVEL ${String(number).padStart(2, '0')}`;
  $('levelTitle').textContent = currentLevel.name;
  $('hint').textContent = 'Drag the pigeon backwards, then release!';
  resetRound(); show('game'); last = 0;
  if (raf) cancelAnimationFrame(raf);
  raf = requestAnimationFrame(loop);
}
function resetRound() {
  bird = { x: 150, y: 300, vx: 0, vy: 0, r: 20 };
  launched = false; dragging = false;
  blocks = [
    { x: 620, y: 330, w: 28, h: 100, hp: 1 }, { x: 650, y: 330, w: 28, h: 100, hp: 1 },
    { x: 635, y: 270, w: 110, h: 22, hp: 1 }, { x: 720, y: 330, w: 28, h: 100, hp: 1 }
  ];
  targetBodies = [{ x: 675, y: 235, r: 19, alive: true }, { x: 675, y: 300, r: 17, alive: true }];
  draw();
}
function draw() {
  ctx.clearRect(0, 0, 900, 440);
  const sky = ctx.createLinearGradient(0, 0, 0, 440);
  sky.addColorStop(0, '#9ee0fa'); sky.addColorStop(1, '#e8f8ff');
  ctx.fillStyle = sky; ctx.fillRect(0, 0, 900, 440);
  ctx.fillStyle = '#75c66d'; ctx.fillRect(0, 385, 900, 55);
  ctx.fillStyle = '#579e50'; ctx.fillRect(0, 385, 900, 8);
  ctx.strokeStyle = '#8a4e2d'; ctx.lineWidth = 10; ctx.beginPath();
  ctx.moveTo(130, 385); ctx.lineTo(130, 285); ctx.moveTo(110, 285); ctx.lineTo(130, 300);
  ctx.moveTo(150, 285); ctx.lineTo(130, 300); ctx.stroke();
  if (!launched) {
    ctx.strokeStyle = '#9a5a34'; ctx.lineWidth = 5; ctx.beginPath();
    ctx.moveTo(130, 300); ctx.lineTo(bird.x, bird.y); ctx.stroke();
  }
  if (dragging) {
    const dx = 150 - bird.x, dy = 300 - bird.y;
    ctx.setLineDash([7, 7]); ctx.strokeStyle = 'white'; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.moveTo(bird.x, bird.y); ctx.lineTo(bird.x + dx * 2, bird.y + dy * 2);
    ctx.stroke(); ctx.setLineDash([]);
  }
  blocks.forEach((b) => {
    if (b.hp <= 0) return;
    ctx.fillStyle = '#dba365'; ctx.fillRect(b.x, b.y, b.w, b.h);
    ctx.strokeStyle = '#9c633c'; ctx.lineWidth = 4; ctx.strokeRect(b.x, b.y, b.w, b.h);
  });
  targetBodies.forEach((t) => {
    if (!t.alive) return;
    ctx.fillStyle = '#ffcb55'; ctx.beginPath(); ctx.arc(t.x, t.y, t.r, 0, Math.PI * 2); ctx.fill();
    ctx.strokeStyle = '#9d6b28'; ctx.lineWidth = 3; ctx.stroke();
    ctx.fillStyle = '#253a4e'; ctx.beginPath(); ctx.arc(t.x - 6, t.y - 3, 2, 0, 7);
    ctx.arc(t.x + 6, t.y - 3, 2, 0, 7); ctx.fill();
  });
  ctx.font = '36px serif'; ctx.textAlign = 'center'; ctx.fillText('🐦', bird.x, bird.y + 12);
  ctx.textAlign = 'left';
}
function loop(timestamp) {
  if (!currentLevel) return;
  const dt = Math.min((timestamp - last) / 1000 || 0, 0.032); last = timestamp;
  if (launched && !won) {
    bird.vy += 480 * dt; bird.x += bird.vx * dt; bird.y += bird.vy * dt;
    bird.vx *= Math.pow(0.995, dt * 60);
    if (bird.y + bird.r > 385) { bird.y = 385 - bird.r; bird.vy *= -0.32; bird.vx *= 0.78; }
    if (bird.x > 920 || bird.y > 470) finishBird();
    checkHits();
    if (launched && bird.vx ** 2 + bird.vy ** 2 < 80 && bird.x > 200 && bird.y < 385) finishBird();
  }
  draw(); raf = requestAnimationFrame(loop);
}
function checkHits() {
  targetBodies.forEach((t) => {
    if (t.alive && Math.hypot(bird.x - t.x, bird.y - t.y) < bird.r + t.r + 5) {
      t.alive = false; targets++; score += 500; $('score').textContent = score; toast('Target hit! +500');
    }
  });
  blocks.forEach((b) => {
    if (b.hp > 0 && bird.x + bird.r > b.x && bird.x - bird.r < b.x + b.w &&
        bird.y + bird.r > b.y && bird.y - bird.r < b.y + b.h) {
      b.hp = 0; score += 100; $('score').textContent = score; bird.vx *= -0.35; bird.vy *= -0.3;
    }
  });
  if (targetBodies.every((t) => !t.alive)) winLevel();
}
function finishBird() {
  if (won || !launched) return;
  launched = false; birds--; $('birdsLeft').textContent = birds;
  if (birds <= 0) endAttempt(false);
  else { $('hint').textContent = 'Bird used! Aim your next shot.'; bird = { x: 150, y: 300, vx: 0, vy: 0, r: 20 }; }
}
function winLevel() { if (won) return; won = true; endAttempt(true); }
async function endAttempt(completed) {
  won = completed;
  const stars = completed ? (score >= 1200 ? 3 : score >= 600 ? 2 : 1) : 0;
  const duration = Math.max(0, Math.round((Date.now() - startedAt) / 1000));
  $('resultEmoji').textContent = completed ? '🏆' : '💨';
  $('resultTitle').textContent = completed ? 'Level cleared!' : 'Out of pigeons!';
  $('resultText').textContent = completed
    ? `You eliminated every target and earned ${stars} star${stars === 1 ? '' : 's'}.`
    : 'Give it another shot. You can do it!';
  $('resultScore').textContent = score;
  $('resultNextBtn').classList.toggle('hidden',
    !completed || !levels.some((l) => l.level_number === currentLevel.level_number + 1));
  show('result');
  if (!player) { toast('Preview mode: cloud saving is unavailable.'); return; }
  try {
    const { error } = await supabase.rpc('record_level_attempt', {
      p_level_number: currentLevel.level_number, p_score: score, p_pigeons_used: 3 - birds,
      p_targets_hit: targets, p_completed: completed, p_duration_seconds: duration, p_stars_earned: stars
    });
    if (error) throw error;
    await loadLevels();
  } catch (error) { console.error(error); toast(error.message || 'Cloud save failed.'); }
}
function pointerPosition(event) {
  const rect = canvas.getBoundingClientRect();
  return { x: (event.clientX - rect.left) * canvas.width / rect.width,
    y: (event.clientY - rect.top) * canvas.height / rect.height };
}
canvas.addEventListener('pointerdown', (event) => {
  if (launched || !currentLevel) return;
  const p = pointerPosition(event);
  if (Math.hypot(p.x - bird.x, p.y - bird.y) < 55) {
    dragging = true; canvas.setPointerCapture(event.pointerId);
  }
});
canvas.addEventListener('pointermove', (event) => {
  if (!dragging) return;
  const p = pointerPosition(event), dx = p.x - 150, dy = p.y - 300;
  const distance = Math.hypot(dx, dy), scale = distance > 85 ? 85 / distance : 1;
  bird.x = 150 + dx * scale; bird.y = 300 + dy * scale; draw();
});
canvas.addEventListener('pointerup', () => {
  if (!dragging) return;
  dragging = false;
  const dx = 150 - bird.x, dy = 300 - bird.y;
  if (Math.hypot(dx, dy) > 8) {
    launched = true; bird.vx = dx * 11.5; bird.vy = dy * 11.5; $('hint').textContent = 'Direct hit!';
  }
});
$('playBtn').addEventListener('click', () => show('levels'));
document.querySelectorAll('[data-home]').forEach((b) => b.addEventListener('click', () => show('home')));
document.querySelectorAll('[data-levels]').forEach((b) => b.addEventListener('click', () => {
  if (raf) cancelAnimationFrame(raf); show('levels');
}));
$('restartBtn').addEventListener('click', () => startLevel(currentLevel.level_number));
$('retryBtn').addEventListener('click', () => startLevel(currentLevel.level_number));
function nextLevel() {
  const next = levels.find((l) => l.level_number === currentLevel.level_number + 1);
  if (next) startLevel(next.level_number); else show('levels');
}
$('nextBtn').addEventListener('click', nextLevel);
$('resultNextBtn').addEventListener('click', nextLevel);
$('settingsBtn').addEventListener('click', async () => {
  if (player) {
    const { data, error } = await supabase.from('game_settings').select('*')
      .eq('player_id', player.id).maybeSingle();
    if (!error && data) { $('music').value = data.music_volume; $('sfx').value = data.sfx_volume; }
  }
  show('settings');
});
$('saveSettings').addEventListener('click', async () => {
  if (!player) { toast('Cloud settings require a connected player.'); return; }
  const { error } = await supabase.from('game_settings').upsert({
    player_id: player.id, music_volume: Number($('music').value), sfx_volume: Number($('sfx').value)
  }, { onConflict: 'player_id' });
  if (error) toast(error.message); else { toast('Settings saved!'); show('home'); }
});
connectPlayer();
show('home');
