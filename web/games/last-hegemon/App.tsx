import { InstallBanner } from '../shared/InstallBanner';
import { useCallback, useEffect, useLayoutEffect, useMemo, useRef, useState } from 'react';
import { asset } from './assets/art.ts';
import { CardView } from './components/CardView.tsx';
import { Button } from './components/Button.tsx';
import { Modal, type DialogContent } from './components/Modal.tsx';
import { type Inspect } from './components/BoardPanels.tsx';
import { Intro } from './features/intro/Intro.tsx';
import { CarrierStage } from './features/menu/CarrierStage.tsx';
import { Menu } from './features/menu/Menu.tsx';
import { SettingsForm } from './features/menu/SettingsForm.tsx';
import { SlotList } from './features/saves/SlotList.tsx';
import { NewGame } from './features/setup/NewGame.tsx';
import { Mission, MissionNavigation } from './features/mission/Mission.tsx';
import { playDamageSound } from './features/mission/damage-sound.ts';
import { BoardTour, TrainingIntro, TrainingPractice } from './features/tutorial/TrainingScreen.tsx';
import {
  clearPreviousTurnMessage, damageImpact, isTerminal, previewAiMove,
  type AiPlayback, type BoardAction, type DamageImpact,
} from './logic/mission.ts';
import { createBoard, type Board } from './logic/rules.ts';
import { loadSettings, saveSettings, saveSlot } from './logic/storage.ts';
import { createTraining, train, type Training } from './logic/tutorial.ts';

type View =
  | { screen: 'intro' | 'menu' | 'setup' }
  | { screen: 'tutorial-intro'; step: number }
  | { screen: 'tutorial-tour' | 'tutorial-deploy'; training: Training; hullIntro: boolean; revision: number }
  | { screen: 'mission'; board: Board; status: string; aiResult?: AiPlayback; impact?: DamageImpact };

const aiRevealMs = 3600;
const aiResultMs = 3200;
const damageImpactMs = 720;

export function App() {
  const [view, setView] = useState<View>({ screen: 'intro' });
  const [settings, setSettings] = useState(loadSettings);
  const [dialog, setDialog] = useState<DialogContent | null>(null);
  const music = useRef<HTMLAudioElement>(null);
  const sound = useRef<AudioContext | null>(null);
  const mission = view.screen === 'mission' ? view : null;
  const board = mission?.board;
  const aiResult = mission?.aiResult;
  const impact = mission?.impact;
  const screen = view.screen;
  const planned = useMemo(() => {
    if (!board || aiResult || impact || board.turn.seat === 0 || isTerminal(board)) return null;
    return previewAiMove(board);
  }, [board, aiResult, impact]);

  useLayoutEffect(() => {
    document.body.dataset.screen = screen;
    return () => { delete document.body.dataset.screen; };
  }, [screen]);

  useEffect(() => {
    const audio = music.current!;
    audio.volume = settings.music / 100;
    audio.muted = screen === 'intro';
    if (screen === 'intro' || screen === 'mission' || !settings.music) audio.pause();
    else void audio.play().catch(() => {});
  }, [screen, settings.music]);

  useEffect(() => {
    if (dialog || !board || isTerminal(board) || (!planned && !aiResult)) return;
    const timer = window.setTimeout(() => {
      setView(current => {
        if (current.screen !== 'mission' || current.board !== board || current.aiResult !== aiResult) return current;
        if (!planned) return { ...current, aiResult: undefined };
        return {
          screen: 'mission', board: planned.next, status: '', aiResult: planned.playback,
          impact: damageImpact(board, planned.next),
        };
      });
    }, planned ? aiRevealMs : aiResultMs);
    return () => window.clearTimeout(timer);
  }, [board, aiResult, dialog, planned]);

  useLayoutEffect(() => {
    if (!impact) return;
    if (sound.current) playDamageSound(sound.current, settings.effects);
    const timer = window.setTimeout(() => {
      setView(current => current.screen === 'mission' && current.impact === impact
        ? { ...current, impact: undefined } : current);
    }, damageImpactMs);
    return () => window.clearTimeout(timer);
  }, [impact, settings.effects]);

  useEffect(() => () => { void sound.current?.close(); }, []);

  function unlockSound() {
    if (!settings.effects || !window.AudioContext) return;
    sound.current ??= new AudioContext();
    void sound.current.resume().catch(() => {});
  }

  const menu = useCallback(() => {
    setView({ screen: 'menu' });
  }, []);

  function setup() {
    setView({ screen: 'setup' });
  }

  function go(step: number) {
    if (step === 0 || step === 3) {
      setView({ screen: 'tutorial-intro', step });
    } else {
      setView({
        screen: step === 1 ? 'tutorial-tour' : 'tutorial-deploy',
        training: createTraining(step), hullIntro: step === 7, revision: 0,
      });
    }
  }

  function closeDialog() {
    setDialog(null);
  }

  const inspect: Inspect = (title, cards) => {
    setDialog({
      title, layout: 'footer',
      content: cards.length ? <div className="cards pile-cards">
        {cards.map((card, index) => <CardView key={index} card={card} />)}
      </div> : <p>No cards.</p>,
    });
  };

  function showSlots(saving: boolean) {
    setDialog({
      title: saving ? 'Save mission' : 'Load Mission',
      layout: saving ? 'header' : 'footer',
      content: <SlotList saving={saving} onChoose={(slot, stored) => {
        if (saving && board) {
          if (!saveSlot(slot, board)) return false;
          setView(current => current.screen === 'mission'
            ? { ...current, status: 'Mission saved in Slot ' + slot + '.' }
            : current);
        } else if (stored) {
          unlockSound();
          clearPreviousTurnMessage(stored);
          setView({ screen: 'mission', board: stored, status: 'Loaded Slot ' + slot + '.' });
        }
        closeDialog();
        return true;
      }} />,
    });
  }

  function showSettings() {
    setDialog({
      title: 'Settings', layout: 'footer',
      footer: <Button primary type="submit" form="settings-form">Save Settings</Button>,
      content: <SettingsForm initial={settings} onSave={next => {
        setSettings(next);
        if (!saveSettings(next)) return false;
        closeDialog();
        return true;
      }} />,
    });
  }

  function act(action: BoardAction) {
    if (!board) return false;
    const next = structuredClone(board);
    if (!action(next)) return false;
    clearPreviousTurnMessage(next, board);
    setView(current => current.screen === 'mission' && current.board === board
      ? { screen: 'mission', board: next, status: '', impact: damageImpact(board, next) ?? current.impact }
      : current);
    return true;
  }

  return <>
    {screen === 'menu' && <InstallBanner name="Last Hegemon" />}
    <audio ref={music} src={asset('menu_music.mp3')} loop preload="none" />
    {screen === 'intro' ? <Intro effects={settings.effects} start={() => {
      const audio = music.current!;
      if (settings.music) {
        audio.muted = true;
        void audio.play().catch(() => {});
      }
    }} finish={menu} /> : <>
      {(screen === 'menu' || screen === 'setup') && <header className="site-bar">
        <a href="../../#games">← Mossy Tree Studio</a>
      </header>}
      <main className="game-shell">
        {(screen === 'menu' || screen === 'mission') && <header className="game-titlebar">
          <h1>Last Hegemon</h1>
          {board && !isTerminal(board) && <MissionNavigation menu={menu} save={() => showSlots(true)}
            openDialog={setDialog} closeDialog={closeDialog} />}
        </header>}
        {screen === 'menu' && <>
          <p className="command-panel"><span>Awaiting Crew Command</span></p>
          <CarrierStage />
        </>}
        <div id="game-ui">
          {screen === 'menu' && <Menu newGame={setup} load={() => showSlots(false)} learn={() => go(0)} settings={showSettings} />}
          {screen === 'setup' && <NewGame back={menu} launch={(name, difficulty, role, ai) => {
            unlockSound();
            setView({ screen: 'mission', board: createBoard(name, difficulty, role, ai), status: '' });
          }} />}
          {view.screen === 'mission' && <Mission board={view.board} status={view.status} inspect={inspect} act={act}
            playback={planned?.playback ?? view.aiResult} showingPreview={Boolean(planned)} impact={impact}
            openDialog={setDialog} closeDialog={closeDialog} menu={menu} />}
          {view.screen === 'tutorial-intro' && <TrainingIntro step={view.step} go={go} menu={menu} />}
          {view.screen === 'tutorial-tour' && <BoardTour board={view.training.board} inspect={inspect} go={go} menu={menu} />}
          {view.screen === 'tutorial-deploy' && <TrainingPractice
            key={[view.training.step, view.hullIntro, view.revision].join(':')}
            training={view.training} hullIntro={view.hullIntro} showPractice={() => setView({ ...view, hullIntro: false })}
            inspect={inspect} go={go} menu={menu} newGame={setup} train={indices => {
              const training = structuredClone(view.training);
              if (train(training, indices)) setView({ ...view, training, revision: view.revision + 1 });
            }} />}
        </div>
      </main>
    </>}
    {dialog && <Modal title={dialog.title} footer={dialog.footer} layout={dialog.layout} closeLabel={dialog.closeLabel}
      onClose={closeDialog}>{dialog.content}</Modal>}
  </>;
}
