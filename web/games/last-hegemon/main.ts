import { asset, cardFrame, cardLabel, cardSheets } from './art.ts';
import {
  activeSystems, attackError, canHold, canUseRole, command, createBoard, currentHand, deploy,
  difficulties, evade, factions, failCounterstrike, hold, pay, plotCourse, pulse, reboot, repair,
  roles, salvage, sequence, ships, stats, stepAI, systemNames, totalValue,
  type Board, type Card, type Difficulty, type Role,
} from './rules.ts';
import { loadSettings, loadSlot, saveSettings, saveSlot, slots } from './storage.ts';
import { boardTour, createTraining, hullCheckIntroduction, lessons, train, type Training } from './tutorial.ts';
import { missionReference, roleDescriptions } from './reference.ts';
import { stormIntro } from '../shared/storm-intro.ts';

const ui = document.querySelector<HTMLDivElement>('#game-ui')!;
const dialog = document.querySelector<HTMLDialogElement>('#dialog')!;
const stage = document.querySelector<HTMLDivElement>('#stage')!;
const shell = document.querySelector<HTMLElement>('.game-shell')!;
const bar = document.querySelector<HTMLElement>('.site-bar')!;
const missionNavigation = document.querySelector<HTMLElement>('.mission-navigation')!;
const storm = document.querySelector<HTMLElement>('#storm')!;
const stageFallback = document.createElement('div');
stageFallback.className = 'stage-fallback';
stage.append(stageFallback);
const settings = loadSettings();
const motionPreference = matchMedia('(prefers-reduced-motion: reduce)');
const music = new Audio();
music.preload = 'none';
music.src = asset('menu_music.mp3');
music.loop = true;

let board: Board | null = null;
let training: Training | null = null;
let selected = new Set<number>();
let aiTimer: number | undefined;
let display: import('./tactical-scene.ts').TacticalScene | undefined;
let loadingDisplay = false;
let status = '';
const defaultDifficulty: Difficulty = 'Veteran';
let setupDifficulty: Difficulty = defaultDifficulty;
let screen: 'intro' | 'menu' | 'setup' | 'tutorial-intro' | 'tutorial-tour' | 'tutorial-deploy' | 'mission' = 'intro';

function element<K extends keyof HTMLElementTagNameMap>(
  name: K, copy = '', className = '',
): HTMLElementTagNameMap[K] {
  const result = document.createElement(name);
  result.textContent = copy;
  result.className = className;
  return result;
}

function button(copy: string, action: () => void, primary = false): HTMLButtonElement {
  const result = element('button', copy, primary ? 'primary' : '');
  result.type = 'button';
  result.addEventListener('click', action);
  return result;
}

function panel(title: string): HTMLElement {
  const section = element('section', '', 'panel stack');
  section.append(element('h2', title));
  return section;
}

function announce(copy: string): HTMLParagraphElement {
  const result = element('p', copy, 'mission-log');
  result.setAttribute('role', 'status');
  return result;
}

function field(label: string, input: HTMLElement): HTMLLabelElement {
  const result = element('label', label, 'field');
  result.append(input);
  return result;
}

function select(values: readonly string[], current: string): HTMLSelectElement {
  const result = element('select');
  for (const value of values) result.add(new Option(value));
  result.value = current;
  return result;
}

function sound(): void {
  music.volume = settings.music / 100;
  music.muted = screen === 'intro';
  if (screen !== 'intro' && (!board || training) && settings.music) {
    void music.play().catch(() => {});
  } else {
    music.pause();
  }
}

function syncStage(): void {
  const target = board?.currentShip ?? null;
  if (screen === 'menu') {
    const carrier = element('img');
    carrier.alt = '';
    carrier.src = asset('ship_dark.png');
    stageFallback.replaceChildren(carrier);
  } else {
    stageFallback.replaceChildren(...(target ? [cardView(target)] : []));
  }
  display?.setDisplay({
    target,
    showCarrier: screen === 'menu',
    reducedMotion: motionPreference.matches,
    damage: board?.turn.damage ?? 0,
  });
}

function resetView(next: typeof screen): void {
  clearTimeout(aiTimer);
  screen = next;
  document.body.dataset.screen = next;
  bar.hidden = next === 'intro' || (next === 'mission' && !training);
  missionNavigation.hidden = true;
  missionNavigation.replaceChildren();
  if (ui.contains(stage)) shell.insertBefore(stage, ui);
  ui.replaceChildren();
  syncStage();
  sound();
}

function showDialog(title: string, content: HTMLElement, footer?: { action?: HTMLButtonElement }): void {
  const heading = element('h2', title);
  heading.id = 'dialog-title';
  const close = button('Close', () => dialog.close());
  const layout = element('div', '', 'stack');
  if (footer) {
    layout.classList.add('dialog-with-footer');
    const actions = element('div', '', 'dialog-footer');
    actions.append(close);
    layout.append(heading, content);
    if (footer.action) {
      actions.append(footer.action);
      content.append(actions);
    } else {
      layout.append(actions);
    }
  } else {
    const header = element('div', '', 'row spread');
    header.append(heading, close);
    layout.append(header, content);
  }
  dialog.setAttribute('aria-labelledby', heading.id);
  dialog.replaceChildren(layout);
  if (!dialog.open) dialog.showModal();
  clearTimeout(aiTimer);
}

function menu(): void {
  board = null;
  training = null;
  selected.clear();
  resetView('menu');
  const actions = element('nav', '', 'menu-actions');
  actions.setAttribute('aria-label', 'Game menu');
  actions.append(
    button('New Game', setup, true),
    button('Load Game', () => showSlots(false)),
    button('Learn to Play', () => startTraining(0)),
    button('Settings', showSettings),
  );
  ui.append(actions);
}

function setup(): void {
  resetView('setup');
  const content = panel('New Game');
  content.classList.add('setup-panel');
  const form = element('form', '', 'stack');
  const fields = element('div', '', 'form-grid');
  const callsign = element('input');
  callsign.type = 'text';
  callsign.maxLength = 24;
  callsign.placeholder = 'Pilot';
  setupDifficulty = defaultDifficulty;
  const difficulty = select(difficulties, setupDifficulty);
  const rankBadge = element('img', '', 'difficulty-badge');
  rankBadge.alt = '';
  rankBadge.src = asset(setupDifficulty.toLowerCase() + '.png');
  difficulty.addEventListener('change', () => {
    setupDifficulty = difficulty.value as Difficulty;
    rankBadge.src = asset(setupDifficulty.toLowerCase() + '.png');
  });
  const difficultyControls = element('span', '', 'difficulty-controls');
  difficultyControls.append(difficulty, rankBadge);
  let specialist: Role = 'Pilot';
  const ai = select(['0', '1', '2', '3'], '0');
  const roleField = element('fieldset');
  const roleGrid = element('div', '', 'role-grid');
  roleField.append(element('legend', 'Specialist Role'), roleGrid);
  for (const role of roles) {
    const label = element('label', '', 'role-option');
    const radio = element('input');
    radio.type = 'radio';
    radio.name = 'specialist';
    radio.value = role;
    radio.checked = role === specialist;
    radio.addEventListener('change', () => { if (radio.checked) specialist = role; });
    const badge = element('img');
    badge.src = asset(role.toLowerCase() + '.png');
    badge.alt = '';
    label.append(radio, badge, element('strong', role), element('small', roleDescriptions[role]));
    roleGrid.append(label);
  }
  fields.append(field('Autopilot Crew', ai), field('Difficulty', difficultyControls));
  const actions = element('div', '', 'row');
  const launch = element('button', 'Launch Mission', 'primary');
  launch.type = 'submit';
  actions.append(button('Back to Main Menu', menu), launch);
  form.append(field('Call Sign', callsign), roleField, fields, actions);
  form.addEventListener('submit', event => {
    event.preventDefault();
    const name = callsign.value.trim() || 'Pilot';
    board = createBoard(name, setupDifficulty, specialist, Number(ai.value));
    training = null;
    selected.clear();
    status = '';
    renderBoard();
  });
  content.append(form);
  ui.append(content);
  const heading = content.querySelector('h2')!;
  heading.tabIndex = -1;
  heading.focus({ preventScroll: true });
}

function showSettings(): void {
  const fields = element('form', '', 'stack settings-form');
  const slider = (label: string, initial: number) => {
    const input = element('input');
    input.type = 'range';
    input.min = '0';
    input.max = '100';
    input.value = String(initial);
    const output = element('output', initial + '%');
    input.addEventListener('input', () => { output.value = input.value + '%'; });
    const group = field(label, input);
    group.append(output);
    return { input, group };
  };
  const musicSetting = slider('Music Volume', settings.music);
  const effects = slider('Sound Effects Volume', settings.effects);
  const save = element('button', 'Save Settings', 'primary');
  save.type = 'submit';
  const result = announce('');
  fields.append(musicSetting.group, effects.group, result);
  fields.addEventListener('submit', event => {
    event.preventDefault();
    Object.assign(settings, {
      music: Number(musicSetting.input.value), effects: Number(effects.input.value),
    });
    sound();
    if (saveSettings(settings)) dialog.close();
    else result.textContent = 'Settings are active for this session. Browser storage is unavailable.';
  });
  showDialog('Settings', fields, { action: save });
}

function intro(): void {
  resetView('intro');
  shell.hidden = true;
  storm.hidden = false;
  stormIntro(storm, { effects: settings.effects, reduceMotion: motionPreference.matches }, () => {
    if (settings.music) {
      music.muted = true;
      void music.play().catch(() => {});
    }
  }, () => {
    storm.hidden = true;
    shell.hidden = false;
    menu();
    loadDisplay();
    ui.querySelector('button')?.focus({ preventScroll: true });
  });
}

function showSlots(saving: boolean): void {
  const content = element('div', '', 'stack slot-list');
  const result = announce('');
  for (const slot of slots) {
    const stored = loadSlot(slot);
    const description = stored ? stored.crew[0].callsign + ' · ' + stored.difficulty + ' · ' + stored.crew.length + ' crew'
      : stored === undefined ? 'Empty' : 'Unavailable';
    const choice = button('Slot ' + slot + ' · ' + description, () => {
      if (saving && board && !training) {
        if (!saveSlot(slot, board)) {
          result.textContent = 'The mission could not be saved. Browser storage may be full or unavailable.';
          return;
        }
        status = 'Mission saved in Slot ' + slot + '.';
      } else if (stored) {
        board = stored;
        training = null;
        selected.clear();
        status = 'Loaded Slot ' + slot + '.';
      }
      dialog.close();
      renderBoard();
    });
    choice.classList.add('slot');
    choice.disabled = !saving && !stored;
    content.append(choice);
  }
  content.append(result);
  showDialog(saving ? 'Save mission' : 'Load Mission', content, saving ? undefined : {});
}

function startTraining(step: number): void {
  if (step === 0 || step === 3) {
    board = null;
    training = null;
    resetView('tutorial-intro');
    const header = element('div', '', 'row spread tutorial-titlebar');
    header.append(element('h1', 'Last Hegemon'), button('Main Menu', menu));

    const lesson = lessons[step];
    const card = element('section', '', 'tutorial-welcome panel');
    const titleRow = element('div', '', 'tutorial-welcome-heading');
    const title = element('h2', `LEARN TO PLAY · ${step + 1} / ${lessons.length} · ${lesson.title}`);
    title.tabIndex = -1;
    titleRow.append(title, tutorialRestart());

    const copy = element('div', '', 'tutorial-welcome-copy');
    for (const block of lesson.copy.split('\n\n')) {
      const group = element('div');
      group.append(...block.split('\n').map(paragraph => element('p', paragraph)));
      copy.append(group);
    }
    const skip = button('Skip', menu);
    skip.classList.add('tutorial-skip');
    card.append(titleRow, copy, button('Next', () => startTraining(step + 1), true));
    if (step > 0) card.append(button('Previous', () => startTraining(step - 1)));
    card.append(skip);
    ui.append(header, card);
    title.focus({ preventScroll: true });
    window.scrollTo(0, 0);
    return;
  }
  training = createTraining(step);
  board = training.board;
  selected.clear();
  status = '';
  if (step === 1) {
    renderBoardTour(training.board, 0);
    return;
  }
  if (step === 7) renderDeployTraining(training, true);
  else renderBoard();
  if (step !== lessons.length - 1) ui.querySelector('h2')?.focus();
}

function tutorialRestart(): HTMLButtonElement {
  const restart = button('↶', () => startTraining(0));
  restart.classList.add('tutorial-restart');
  restart.setAttribute('aria-label', 'Restart Tutorial');
  return restart;
}

function renderBoardTour(current: Board, index: number): void {
  resetView('tutorial-tour');
  const checkpoint = boardTour[index];
  const last = index === boardTour.length - 1;
  let panel: HTMLElement;
  if (checkpoint.panel === 'enemy') {
    panel = buildEnemyPanel(current, current.currentShip && cardView(current.currentShip));
  } else if (checkpoint.panel === 'decks') {
    panel = buildDeckPanel(current);
  } else {
    panel = element('section', '', 'panel stack');
    const hand = currentHand(current);
    const grid = element('div', '', 'hand-grid');
    hand.forEach((card, position) => {
      const slot = element('div', '', 'hand-slot');
      const face = cardView(card);
      if (position === 0) face.dataset.tourTarget = 'hand-card';
      slot.append(face);
      grid.append(slot);
    });
    const browse = handNavigation(grid, hand);
    browse.dataset.tourTarget = 'browse';
    panel.append(element('h3', 'Your Hand'), grid, browse);
  }
  panel.classList.add('tour-preview');
  const target = checkpoint.target === checkpoint.panel
    ? panel : panel.querySelector(`[data-tour-target="${checkpoint.target}"]`);
  target?.classList.add('tour-highlight');

  const caption = element('section', '', 'tutorial-welcome panel tour-caption');
  const heading = element('div', '', 'tutorial-welcome-heading');
  const title = element('h2', `${index + 1}/${boardTour.length} · Board Layout: ${checkpoint.title}`);
  title.tabIndex = -1;
  heading.append(title, tutorialRestart());
  const actions = element('div', '', 'tour-actions');
  actions.append(
    button('Previous', () => index > 0 ? renderBoardTour(current, index - 1) : startTraining(0)),
    button(last ? 'Next Step' : 'Next', () => last ? startTraining(2) : renderBoardTour(current, index + 1), true),
  );
  const skip = button('Skip', menu);
  skip.classList.add('tutorial-skip');
  caption.append(heading, element('p', checkpoint.copy), actions, skip);
  ui.append(panel, caption);
  title.focus({ preventScroll: true });
  window.scrollTo(0, 0);
}

function finish(action: () => boolean, returnFocus = true): void {
  if (!action()) return;
  selected.clear();
  status = '';
  renderBoard();
  if (returnFocus) ui.querySelector<HTMLElement>('h2')?.focus({ preventScroll: true });
}

function cardView(card: Card, click?: () => void, active = false): HTMLElement {
  const result = click ? button('', click) : element('div');
  result.className = click ? 'card' : 'card-face';
  const name = cardLabel(card);
  result.setAttribute('aria-label', name);
  if (click) result.setAttribute('aria-pressed', String(active));
  const art = element('span', '', 'card-art');
  const frame = cardFrame(card);
  art.style.backgroundImage = 'url("' + asset(cardSheets[card.rank] + '.png') + '")';
  art.style.backgroundPosition = (frame % 2) * 100 + '% ' + Math.floor(frame / 2) * 100 + '%';
  result.append(art, element('span', name, 'card-name'));
  return result;
}

function inspect(title: string, cards: Card[]): void {
  const content = element('div', '', cards.length ? 'cards pile-cards' : '');
  if (cards.length) content.append(...cards.map(card => cardView(card)));
  else content.append(element('p', 'No cards.'));
  showDialog(title, content, {});
}

function handNavigation(grid: HTMLElement, hand: Card[]): HTMLElement {
  const toolbar = element('div', '', 'hand-navigation');
  let page = 0;
  const count = element('span');
  const previous = button('', () => browse(page - 1));
  const next = button('', () => browse(page + 1));
  previous.setAttribute('aria-label', 'Previous card');
  next.setAttribute('aria-label', 'Next card');
  toolbar.append(previous, count, next);

  function renderCounter(): void {
    count.textContent = (page + 1) + ' / ' + hand.length;
    previous.disabled = page === 0;
    next.disabled = page === hand.length - 1;
  }
  function browse(index: number): void {
    page = Math.max(0, Math.min(hand.length - 1, index));
    grid.scrollTo({ left: grid.clientWidth * page, behavior: motionPreference.matches ? 'instant' : 'smooth' });
    renderCounter();
  }
  grid.addEventListener('scroll', () => {
    if (!grid.clientWidth) return;
    page = Math.min(hand.length - 1, Math.max(0, Math.round(grid.scrollLeft / grid.clientWidth)));
    renderCounter();
  }, { passive: true });
  renderCounter();
  return toolbar;
}

function pickPile(title: string, cards: Card[], min: number, max: number, confirm: (indices: number[]) => void): HTMLElement {
  const chosen = new Set<number>();
  const content = element('div', '', 'stack');
  const grid = element('div', '', 'cards pile-cards');
  const count = announce('0 selected');
  const submit = button(title, () => confirm([...chosen]), true);
  submit.disabled = true;
  cards.forEach((card, index) => {
    const option = cardView(card, () => {
      if (chosen.has(index)) chosen.delete(index);
      else if (chosen.size < max) chosen.add(index);
      option.setAttribute('aria-pressed', String(chosen.has(index)));
      count.textContent = chosen.size + ' selected';
      submit.disabled = chosen.size < min;
    });
    grid.append(option);
  });
  content.append(grid, count, submit);
  return content;
}

function navigator(current: Board): void {
  const order = sequence(Math.min(4, current.supply.length));
  const content = element('div', '', 'stack');
  function render(focusIndex?: number): void {
    const list = element('ol', '', 'stack');
    let focus: HTMLButtonElement | undefined;
    order.forEach((index, position) => {
      const item = element('li');
      item.append(element('span', cardLabel(current.supply[index]) + ' '));
      if (position > 0) {
        const earlier = button('Move earlier', () => {
          [order[position - 1], order[position]] = [order[position], order[position - 1]];
          render(index);
        });
        earlier.setAttribute('aria-label', 'Move ' + cardLabel(current.supply[index]) + ' earlier');
        item.append(earlier);
        if (index === focusIndex) focus = earlier;
      }
      list.append(item);
    });
    const confirm = button('Set Supply order', () => {
      if (!plotCourse(current, order)) return;
      dialog.close();
      selected.clear();
      renderBoard();
    }, true);
    content.replaceChildren(element('p', 'Cards are drawn from the top of this list.'), list, confirm);
    if (focusIndex !== undefined) (focus ?? confirm).focus();
  }
  render();
  showDialog('Plot Course', content);
}

function buildEnemyPanel(current: Board, shipView: HTMLElement | null): HTMLElement {
  const { turn } = current;
  const [attack, hull] = stats(current);
  const target = current.currentShip
    ? 'Current Enemy · ' + ships[current.currentShip.rank] + ' (' + factions[current.currentShip.suit] + ')'
    : 'Armada defeated';
  const enemyPanel = element('section', '', 'panel stack enemy-panel');
  enemyPanel.append(element('h3', target));
  if (current.currentShip && shipView) {
    shipView.dataset.tourTarget = 'current-enemy';
    enemyPanel.append(shipView);
  }
  const metrics = element('dl', '', 'metrics');
  for (const [name, number] of [
    ['Hull', Math.max(0, hull - turn.damage) + ' / ' + hull],
    ['Attack', String(attack)], ['Shields', String(turn.shields)],
  ]) {
    const pair = element('div');
    pair.dataset.tourTarget = name.toLowerCase();
    pair.append(element('dt', name), element('dd', number));
    metrics.append(pair);
  }
  const battleLine = button('Battle Line · ' + turn.damage + ' damage', () =>
    inspect('Battle Line', [...turn.line, ...turn.tags]));
  battleLine.dataset.tourTarget = 'battle-line';
  enemyPanel.append(metrics, battleLine);
  if (turn.disrupted) enemyPanel.append(element('p', 'Enemy disrupted', 'muted'));
  return enemyPanel;
}

function buildDeckPanel(current: Board, openScrap = () => inspect('Scrap', current.scrap)): HTMLElement {
  const deckPanel = element('section', '', 'panel stack deck-panel');
  const decks = element('div', '', 'deck-data');
  const armada = element('span', 'Armada (' + current.armada.length + ')');
  const supply = element('span', 'Supply ');
  const supplyCount = element('span', `(${current.supply.length})`);
  supplyCount.dataset.tourTarget = 'supply-count';
  supply.append(supplyCount);
  const scrap = button('Scrap (' + current.scrap.length + ')', openScrap);
  armada.dataset.tourTarget = 'armada';
  supply.dataset.tourTarget = 'supply';
  scrap.dataset.tourTarget = 'scrap';
  decks.append(armada, supply, scrap);
  if (current.reserve.length) decks.append(element('span', 'Reserve EMP (' + current.reserve.length + ')'));
  const sensor = element('div', '', 'sensor-content');
  if (current.sensorShip) {
    const preview = cardView(current.sensorShip);
    preview.setAttribute('aria-label', ships[current.sensorShip.rank] + ' ' + cardLabel(current.sensorShip));
    preview.dataset.tourTarget = 'sensor';
    sensor.append(preview);
  }
  sensor.append(decks);
  deckPanel.append(element('h3', 'Sensor Range'), sensor);
  return deckPanel;
}

function renderDeployTraining(tutorial: Training, hullIntro = false): void {
  resetView('tutorial-deploy');
  const { board: current, done, step } = tutorial;
  const scan = step === 4;
  const repairLesson = step === 5;
  const hullPractice = step === 7 && !hullIntro;
  const capture = hullPractice && done;
  const counterstrike = step === 8;
  const finalLesson = step === lessons.length - 1;
  const choosingScrap = repairLesson && !done && current.turn.phase === 'repair';
  const lesson = lessons[step];
  const lessonPanel = element('section', '', 'panel deploy-lesson');
  const scroll = element('div', '', 'deploy-lesson-scroll');
  scroll.tabIndex = 0;
  const card = element('div', '', 'tutorial-welcome panel');
  const heading = element('div', '', 'tutorial-welcome-heading');
  const title = element('h2', `LEARN TO PLAY · ${step + 1} / ${lessons.length} · ${lesson.title}`);
  title.tabIndex = -1;
  heading.append(title, tutorialRestart());
  const copy = element('div', '', 'deploy-lesson-copy');
  const explanation = hullIntro ? hullCheckIntroduction : lesson.copy;
  for (const paragraph of explanation.split('\n\n')) copy.append(element('p', paragraph));
  card.append(heading, copy);
  scroll.append(card);
  if (capture) {
    const preview = element('div', '', 'stack capture-preview');
    const ship = element('div', '', 'capture-ship tour-highlight');
    if (current.currentShip) ship.append(cardView(current.currentShip));
    const enemy = buildEnemyPanel(current, ship);
    enemy.classList.add('deploy-result');
    const decks = buildDeckPanel(current);
    decks.classList.add('tutorial-compact-decks');
    preview.append(enemy, decks);
    ui.append(preview);
  } else if (hullIntro || (done && !scan && !repairLesson && !counterstrike && !finalLesson)) {
    const enemy = buildEnemyPanel(current, current.currentShip && cardView(current.currentShip));
    enemy.classList.add('deploy-result');
    const hull = enemy.querySelector('[data-tour-target="hull"]');
    const battleLine = enemy.querySelector('[data-tour-target="battle-line"]');
    const firstHighlight = hullIntro ? battleLine : hull;
    firstHighlight?.classList.add('tour-highlight');
    if (hullIntro || step === 6) {
      const nextHighlight = hullIntro ? hull : battleLine;
      window.setTimeout(() => {
        if (!enemy.isConnected) return;
        firstHighlight?.classList.remove('tour-highlight');
        nextHighlight?.classList.add('tour-highlight');
      }, 2800);
    }
    const played = element('div', '', 'deploy-played-cards');
    played.append(...current.turn.line.map(card => cardView(card)));
    enemy.append(played);
    ui.append(enemy);
  }
  if (!hullIntro && ((!done && !choosingScrap) || scan || counterstrike || finalLesson)) {
    const hand = currentHand(current);
    const preview = element('div', '', 'stack scan-preview');
    if (done && !finalLesson) {
      const decks = buildDeckPanel(current);
      if (counterstrike) decks.classList.add('tutorial-compact-decks');
      const highlight = counterstrike ? 'scrap' : 'supply';
      decks.querySelector(`[data-tour-target="${highlight}"]`)?.classList.add('tour-highlight');
      preview.append(decks);
    }
    const handPanel = element('section', '', 'panel stack deploy-hand');
    if (hullPractice) handPanel.classList.add('hull-practice-hand');
    if (finalLesson) handPanel.classList.add('training-complete-hand');
    const cards = element('div', '', 'deploy-hand-cards');
    const grid = element('div', '', 'hand-grid');
    const hint = element('p', 'Tap cards to select', 'deploy-hand-hint');
    const handFeedback = element('div', '', 'deploy-hand-feedback');
    handFeedback.append(hint);
    const requiredPayment = current.turn.remaining;
    const payment = counterstrike && !done ? announce(`0 / ${requiredPayment} (${requiredPayment} required)`) : null;
    if (payment) handFeedback.append(payment);
    const prompt = element('p', `Choose ${lesson.target} from your hand above`, 'deploy-selection-prompt');
    let selectedIndex: number | null = null;
    const deployCard = button(counterstrike ? 'Scrap Card(s)' : 'Deploy', () => {
      const index = selectedIndex;
      if (index !== null) finish(() => train(tutorial, [index]), false);
    }, true);
    deployCard.disabled = true;
    hand.forEach((card, index) => {
      const slot = element('div', '', 'hand-slot');
      const canSelect = !done && cardLabel(card) === lesson.target;
      const face = cardView(card, canSelect ? () => {
        selectedIndex = selectedIndex === index ? null : index;
        face.setAttribute('aria-pressed', String(selectedIndex !== null));
        deployCard.disabled = selectedIndex === null;
        prompt.hidden = selectedIndex !== null;
        hint.textContent = selectedIndex === null ? 'Tap cards to select' : cardLabel(card);
        hint.classList.toggle('is-selected', selectedIndex !== null);
        if (payment) {
          const amount = selectedIndex === null ? 0 : totalValue([card]);
          payment.textContent = `${amount} / ${requiredPayment} (${requiredPayment} required)`;
        }
        cards.classList.remove('tour-highlight');
        face.classList.remove('tour-highlight');
      } : undefined);
      if (hullPractice && canSelect) face.classList.add('tour-highlight');
      slot.append(face);
      grid.append(slot);
    });
    if (scan && !done) cards.classList.add('tour-highlight', 'scan-card-highlight');
    cards.append(grid);
    handPanel.append(element('h3', `Your Hand (${hand.length}) · Swipe to Browse`), cards, handNavigation(grid, hand));
    if (done) {
      preview.append(handPanel);
      ui.append(preview);
    } else {
      handPanel.append(handFeedback);
      ui.append(handPanel);
      card.append(prompt);
      const deployPanel = element('div', '', 'panel deploy-action');
      deployPanel.append(deployCard);
      scroll.append(deployPanel);
    }
  }

  if (choosingScrap) {
    const hint = element('p', 'Tap the highlighted Scrap button above to choose your cards.');
    const required = current.turn.repairCount;
    const choices = pickPile('Return to Supply', current.scrap, required, required,
      indices => finish(() => train(tutorial, indices), false));
    choices.classList.add('repair-scrap-picker');
    choices.hidden = true;
    const decks = buildDeckPanel(current, () => {
      scrap?.classList.remove('tour-highlight');
      hint.hidden = true;
      choices.hidden = false;
      choices.querySelector('button')?.focus();
    });
    const scrap = decks.querySelector<HTMLButtonElement>('[data-tour-target="scrap"]');
    scrap?.classList.add('tour-highlight');
    decks.classList.add('tutorial-compact-decks');
    ui.append(decks);
    card.append(element('p', 'Systems Online · Choose both Scrap cards', 'deploy-selection-prompt'), hint, choices);
    scrap?.focus({ preventScroll: true });
  } else if (repairLesson && done) {
    const decks = buildDeckPanel(current);
    decks.classList.add('tutorial-compact-decks');
    decks.querySelector('[data-tour-target="supply-count"]')?.classList.add('tour-highlight');
    ui.append(decks);
  }

  let feedback: HTMLParagraphElement | undefined;
  let newMission: HTMLButtonElement | undefined;
  if (finalLesson) {
    newMission = button('Start New Mission', () => {
      board = null;
      training = null;
      setup();
    }, true);
    newMission.classList.add('training-start-mission');
    card.append(newMission, button('Back to Main Menu', menu));
  } else if (hullIntro) {
    const next = button('Next', () => {
      renderBoard();
      ui.querySelector('h2')?.focus();
    }, true);
    next.classList.add('hull-check-next');
    card.append(next);
  } else if (done && lesson.feedback) {
    feedback = element('p', lesson.feedback, 'deploy-feedback');
    feedback.tabIndex = -1;
    card.append(feedback, button(step === 6 ? 'Next Step' : 'Next', () => startTraining(step + 1), true));
  }
  card.append(button('Previous', () => startTraining(hullPractice ? step : step - 1)));
  const skip = button('Skip', menu);
  skip.classList.add('tutorial-skip');
  lessonPanel.append(scroll, skip);
  ui.append(lessonPanel);
  if (newMission) {
    scroll.scrollTop = scroll.scrollHeight;
    newMission.focus({ preventScroll: true });
  } else if (capture) {
    title.focus({ preventScroll: true });
  } else if (feedback) {
    scroll.scrollTop = scroll.scrollHeight;
    feedback.focus({ preventScroll: true });
  }
}

function renderBoard(): void {
  if (!board) return menu();
  if (training && [2, 4, 5, 6, 7, 8, 9].includes(training.step)) {
    renderDeployTraining(training);
    return;
  }
  const current = board;
  resetView('mission');
  const { turn, crew } = current;
  const tutorial = training;
  const player = crew[turn.seat];
  const terminal = turn.phase === 'lost' || turn.phase === 'won';
  const header = element('div', '', 'row spread');
  const mission = element('section', '', 'mission-board stack');
  const activeMission = !tutorial && !terminal;
  const navigation = activeMission ? missionNavigation : element('div', '', 'row');
  navigation.append(button('Main Menu', () => {
    if (tutorial || terminal) {
      menu();
      return;
    }
    const confirmation = element('div', '', 'stack');
    confirmation.append(element('p', 'Unsaved mission progress will be lost.'), button('Leave mission', () => {
      dialog.close();
      menu();
    }, true));
    showDialog('Return to the main menu?', confirmation);
  }));
  if (activeMission) {
    navigation.prepend(button('Save Game', () => showSlots(true)));
    missionNavigation.hidden = false;
  }
  if (tutorial) {
    const lessonHeading = element('div');
    lessonHeading.append(
      element('h2', 'Training · ' + lessons[tutorial.step].title),
      element('span', 'Lesson ' + (tutorial.step + 1) + ' of ' + lessons.length, 'muted'),
    );
    header.append(lessonHeading);
  } else if (terminal) {
    header.append(element('h2', turn.phase === 'won' ? 'Victory' : 'Mission lost'));
  }
  if (!activeMission) {
    header.append(navigation);
    mission.append(header);
  }

  if (tutorial) mission.append(element('p', lessons[tutorial.step].copy));
  if (tutorial?.step !== 9) {
    const table = element('div', '', 'battle-table');
    table.append(buildEnemyPanel(current, stage), buildDeckPanel(current));
    if (!tutorial) {
      const crewPanel = element('section', '', 'panel stack crew-panel');
      crewPanel.append(element('h3', 'Crew'));
      const members = element('ul');
      for (const [seat, member] of crew.entries()) {
        const row = element('li');
        row.append(element('strong', member.callsign), element('span', member.role + ' · ' + member.hand.length +
          ' cards' + (seat === turn.seat ? ' · active' : ''), 'muted'));
        members.append(row);
      }
      crewPanel.append(members);
      table.append(crewPanel);
    }
    mission.append(table);
  }

  const turnPanel = element('section', '', 'panel stack turn-panel');
  if (activeMission) {
    const turnHeader = element('div', '', 'turn-header');
    const reference = button('?', showMissionReference);
    reference.classList.add('mission-reference');
    reference.setAttribute('aria-label', 'Mission Reference');
    reference.setAttribute('aria-haspopup', 'dialog');
    turnHeader.append(element('strong', 'Current Player: ' + player.callsign), reference);
    turnPanel.append(turnHeader);
  }
  if (status || turn.message) turnPanel.append(announce([status, turn.message].filter(Boolean).join('\n')));
  if (terminal) mission.append(element('p', turn.captures + ' Perfect Captures.'));

  if (tutorial) {
    const controls = element('div', '', 'row');
    if (tutorial.step > 0) controls.append(button('Previous lesson', () => startTraining(tutorial.step - 1)));
    controls.append(button('Restart lesson', () => startTraining(tutorial.step)));
    if (tutorial.done && tutorial.step < lessons.length - 1) {
      controls.append(button('Next lesson', () => startTraining(tutorial.step + 1), true));
    } else if (tutorial.step === lessons.length - 1) {
      controls.append(button('New Game', () => { board = null; training = null; setup(); }, true));
    }
    mission.append(controls);
    if (tutorial.done) {
      if (turnPanel.childElementCount) mission.append(turnPanel);
      ui.append(mission);
      return;
    }
  }

  if (terminal) {
    if (turnPanel.childElementCount) mission.append(turnPanel);
    ui.append(mission);
    return;
  }

  const canReact = !tutorial && turn.phase === 'counterstrike';
  const manual = turn.seat === 0 || Boolean(tutorial);
  const hand = crew[0].hand;
  const handTitle = 'Your hand · ' + hand.length + ' / ' + current.handLimit;
  const handPanel = element('fieldset', '', 'panel hand-panel');
  const grid = element('div', '', 'cards hand-grid');
  const guide = announce('');
  const actions = element('div', '', 'row');
  const canSelect = manual && (turn.phase === 'deploy' || turn.phase === 'counterstrike');
  const action = button(turn.phase === 'deploy' ? 'Deploy' : 'Scrap cards', () => {
    finish(() => tutorial ? train(tutorial, [...selected]) :
      turn.phase === 'deploy' ? deploy(current, [...selected]) : pay(current, [...selected]));
  }, true);
  const alpha = button('Alpha Strike +5', () => finish(() => deploy(current, [...selected], true)));

  function refreshSelection(): void {
    const cards = [...selected].map(index => hand[index]);
    if (turn.phase === 'deploy') {
      const issue = attackError(cards);
      const systems = activeSystems(current, cards).map(suit => systemNames[suit]);
      action.disabled = Boolean(issue);
      alpha.disabled = Boolean(issue) || cards[0]?.rank === 'EMP';
      guide.textContent = issue || (cards[0]?.rank === 'EMP' ? 'Disruption disables immunity and the faction trait.'
        : totalValue(cards) + ' base attack · ' + (systems.join(', ') || 'system blocked by immunity'));
    } else if (turn.phase === 'counterstrike') {
      action.disabled = !cards.length || totalValue(cards) < turn.remaining;
      guide.textContent = 'Counterstrike · ' + turn.remaining + ' damage to pay · ' + totalValue(cards) + ' selected';
    }
  }

  hand.forEach((card, index) => {
    const allowed = canSelect && (!tutorial || cardLabel(card) === lessons[tutorial.step].target);
    const option = cardView(card, allowed ? () => {
      if (selected.has(index)) selected.delete(index);
      else selected.add(index);
      option.setAttribute('aria-pressed', String(selected.has(index)));
      refreshSelection();
    } : undefined);
    const slot = element('div', '', 'hand-slot');
    slot.append(option);
    grid.append(slot);
  });
  handPanel.append(element('legend', handTitle), grid);
  if (hand.length) handPanel.append(handNavigation(grid, hand));
  if (!hand.length) handPanel.append(element('p', 'Your hand is empty.', 'muted'));
  mission.append(handPanel);

  if (canSelect) {
    actions.append(action);
    turnPanel.append(guide);
    refreshSelection();
  }

  if (manual && turn.phase === 'deploy' && !tutorial) {
    const holdFire = button('Hold Fire', () => finish(() => hold(current)));
    holdFire.disabled = !canHold(current);
    actions.append(holdFire);
    if (canUseRole(current, 0, 'Gunner')) actions.append(alpha);
    if (canUseRole(current, 0, 'Engineer') && current.scrap.length && hand.length < current.handLimit) {
      actions.append(button('Salvage Run', () => {
        const content = pickPile('Recover cards', current.scrap, 1, Math.min(2, current.handLimit - hand.length), indices => {
          if (!salvage(current, indices)) return;
          dialog.close();
          selected.clear();
          renderBoard();
        });
        showDialog('Salvage Run', content);
      }));
    }
    if (canUseRole(current, 0, 'Navigator') && current.supply.length) actions.append(button('Plot Course', () => navigator(current)));
  }

  if (manual && (turn.phase === 'repair' || turn.phase === 'tag_repair')) {
    turnPanel.append(
      element('p', 'Choose ' + turn.repairCount + ' from Scrap to return to the bottom of Supply.'),
      pickPile('Return to Supply', current.scrap, turn.repairCount, turn.repairCount,
        indices => finish(() => tutorial ? train(tutorial, indices) : repair(current, indices))),
    );
  }

  if (manual && turn.phase === 'command' && !tutorial) {
    turnPanel.append(element('p', 'Pass command. Choose who takes the next turn.'));
    crew.forEach((member, index) => actions.append(button(member.callsign, () => finish(() => command(current, index)))));
  }

  let reaction = false;
  if (canReact) {
    if (canUseRole(current, 0, 'Pilot')) {
      actions.append(button('Evasive Maneuvers −5', () => finish(() => evade(current, 0))));
      reaction = true;
    }
    const emp = hand.findIndex(card => card.rank === 'EMP');
    if (!turn.paid && emp >= 0) {
      actions.append(button('Emergency Pulse', () => finish(() => pulse(current, 0, emp))));
      reaction = true;
    }
    if (!turn.paid && current.reserve.length) {
      actions.append(button('Reserve EMP · Emergency Pulse', () => finish(() => pulse(current, 0, 0, true))));
    }
    if (manual && totalValue(currentHand(current)) < turn.remaining) {
      actions.append(button('Accept defeat', () => finish(() => failCounterstrike(current))));
    }
  }
  if (!tutorial && manual && current.reserve.length &&
      (turn.phase === 'deploy' || (turn.phase === 'counterstrike' && !turn.paid))) {
    actions.append(button('Reserve EMP · Reboot', () => finish(() => reboot(current))));
  }
  if (!manual) {
    turnPanel.append(element('p', player.callsign + (reaction ? ' is taking fire. You can help or continue.' : ' is taking a turn.'), 'muted'));
    if (reaction) actions.append(button('Continue AI turn', tickAI, true));
  }

  if (actions.childElementCount) turnPanel.append(actions);
  if (turnPanel.childElementCount) mission.append(turnPanel);
  ui.append(mission);
  queueAI();
}

function tickAI(): void {
  if (board && !dialog.open) finish(() => stepAI(board!), false);
}

function queueAI(): void {
  clearTimeout(aiTimer);
  if (!board || training || dialog.open || board.turn.seat === 0 ||
      board.turn.phase === 'won' || board.turn.phase === 'lost') return;
  if (board.turn.phase === 'counterstrike' && (canUseRole(board, 0, 'Pilot') ||
      (!board.turn.paid && board.crew[0].hand.some(card => card.rank === 'EMP')))) return;
  aiTimer = window.setTimeout(tickAI, 550);
}

function showMissionReference(): void {
  if (!board) return;
  const content = element('div', '', 'stack');
  content.innerHTML = missionReference(board.difficulty);
  showDialog('Mission Reference', content);
}
dialog.addEventListener('close', () => {
  if (dialog.open) return;
  dialog.replaceChildren();
  sound();
  queueAI();
});
intro();

const fonts = element('link');
fonts.rel = 'stylesheet';
fonts.href = 'https://fonts.googleapis.com/css2?family=Barlow:wght@700&family=Sixtyfour&family=Turret+Road:wght@400;700&display=swap';
document.head.append(fonts);

function loadDisplay(): void {
  if (loadingDisplay) return;
  loadingDisplay = true;
  void import('./tactical-scene.ts').then(({ TacticalScene, startTacticalDisplay }) => {
    display = new TacticalScene();
    syncStage();
    startTacticalDisplay(display);
  }).catch(error => {
    console.error('Last Hegemon tactical display could not start.', error);
  });
}

