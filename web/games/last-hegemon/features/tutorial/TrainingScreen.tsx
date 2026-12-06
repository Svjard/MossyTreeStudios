import { useEffect, useRef, useState } from 'react';
import { cardLabel } from '../../assets/art.ts';
import { DeckPanel, EnemyPanel, type Inspect } from '../../components/BoardPanels.tsx';
import { Button } from '../../components/Button.tsx';
import { CardView } from '../../components/CardView.tsx';
import { Hand } from '../../components/Hand.tsx';
import { highlight } from '../../components/highlight.ts';
import { Log } from '../../components/Log.tsx';
import { PilePicker } from '../../components/PilePicker.tsx';
import { currentHand, totalValue, type Board } from '../../logic/rules.ts';
import { boardTour, hullCheckIntroduction, lessons, type Training } from '../../logic/tutorial.ts';

interface Navigation {
  go: (step: number) => void;
  menu: () => void;
}

function TrainingHeading({ title, go }: Pick<Navigation, 'go'> & { title: string }) {
  return <div className="tutorial-welcome-heading">
    <h2 tabIndex={-1}>{title}</h2>
    <Button className="tutorial-restart" aria-label="Restart Tutorial" onClick={() => go(0)}>?</Button>
  </div>;
}

export function TrainingIntro({ step, go, menu }: Navigation & { step: number }) {
  const root = useRef<HTMLElement>(null);
  useEffect(() => {
    root.current?.querySelector('h2')?.focus({ preventScroll: true });
    window.scrollTo(0, 0);
  }, [step]);
  const lesson = lessons[step];
  return <>
    <div className="row spread tutorial-titlebar"><h1>Last Hegemon</h1><Button onClick={menu}>Main Menu</Button></div>
    <section ref={root} className="tutorial-welcome panel">
      <TrainingHeading title={`LEARN TO PLAY — ${step + 1} / ${lessons.length} — ${lesson.title}`} go={go} />
      <div className="tutorial-welcome-copy">
        {lesson.copy.split('\n\n').map(block => <div key={block}>{block.split('\n').map(line => <p key={line}>{line}</p>)}</div>)}
      </div>
      <Button primary onClick={() => go(step + 1)}>Next</Button>
      {step > 0 && <Button onClick={() => go(step - 1)}>Previous</Button>}
      <Button className="tutorial-skip" onClick={menu}>Skip</Button>
    </section>
  </>;
}

export function BoardTour({ board, inspect, go, menu }: Navigation & { board: Board; inspect: Inspect }) {
  const [index, setIndex] = useState(0);
  const caption = useRef<HTMLElement>(null);
  useEffect(() => {
    caption.current?.querySelector('h2')?.focus({ preventScroll: true });
    window.scrollTo(0, 0);
  }, [index]);
  const { panel, target, title, copy } = boardTour[index];
  const ship = board.currentShip;
  const last = index === boardTour.length - 1;
  return <>
    {panel === 'enemy' && <EnemyPanel board={board} inspect={inspect} target={target} className="tour-preview"
      ship={ship && <CardView card={ship} className={highlight(target === 'current-enemy')} />} />}
    {panel === 'decks' && <DeckPanel board={board} inspect={inspect} target={target} className="tour-preview" />}
    {panel === 'hand' && <section key={index} className={'panel stack tour-preview' + highlight(target === 'hand')}>
      <h3>Your Hand</h3>
      <Hand cards={currentHand(board)} highlightBrowse={target === 'browse'} renderCard={(card, position) =>
        <CardView card={card} className={highlight(position === 0 && target === 'hand-card')} />} />
    </section>}
    <section ref={caption} className="tutorial-welcome panel tour-caption">
      <TrainingHeading title={`${index + 1}/${boardTour.length} — Board Layout: ${title}`} go={go} />
      <p>{copy}</p>
      <div className="tour-actions">
        <Button onClick={() => index > 0 ? setIndex(index - 1) : go(0)}>Previous</Button>
        <Button primary onClick={() => last ? go(2) : setIndex(index + 1)}>{last ? 'Next Step' : 'Next'}</Button>
      </div>
      <Button className="tutorial-skip" onClick={menu}>Skip</Button>
    </section>
  </>;
}

export function TrainingPractice({ training, hullIntro, showPractice, inspect, train, go, menu, newGame }: Navigation & {
  training: Training; hullIntro: boolean; showPractice: () => void; inspect: Inspect;
  train: (indices: number[]) => void; newGame: () => void;
}) {
  const { board, done, step } = training;
  const [selection, setSelection] = useState<number | null>(null);
  const [interacted, setInteracted] = useState(false);
  const [scrapOpen, setScrapOpen] = useState(false);
  const [secondHighlight, setSecondHighlight] = useState(false);
  const lesson = lessons[step];
  const scan = step === 4;
  const repair = step === 5;
  const hullPractice = step === 7 && !hullIntro;
  const capture = hullPractice && done;
  const counterstrike = step === 8;
  const finalLesson = step === lessons.length - 1;
  const choosingScrap = repair && !done && board.turn.phase === 'repair';
  const feedback = useRef<HTMLParagraphElement>(null);
  const scroll = useRef<HTMLDivElement>(null);
  const scrap = useRef<HTMLButtonElement>(null);
  const picker = useRef<HTMLDivElement>(null);
  const start = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    if (hullIntro || (step === 6 && done)) {
      const timer = window.setTimeout(() => setSecondHighlight(true), 2800);
      return () => window.clearTimeout(timer);
    }
  }, [hullIntro, step, done]);

  useEffect(() => {
    if (feedback.current || start.current) scroll.current?.scrollTo(0, scroll.current.scrollHeight);
    (start.current ?? feedback.current ?? scrap.current ?? scroll.current?.querySelector('h2'))?.focus({ preventScroll: true });
  }, []);
  useEffect(() => {
    if (scrapOpen) picker.current?.querySelector('button')?.focus();
  }, [scrapOpen]);

  const hand = currentHand(board);
  const handPanel = !hullIntro && ((!done && !choosingScrap) || scan || counterstrike || finalLesson) &&
    <section className={'panel stack deploy-hand' + (hullPractice ? ' hull-practice-hand' : '') + (finalLesson ? ' training-complete-hand' : '')}>
      <h3>Your Hand ({hand.length}) — Swipe to Browse</h3>
      <Hand cards={hand} gridWrapper={row => <div className={'deploy-hand-cards' + (scan && !done && !interacted ? ' tour-highlight scan-card-highlight' : '')}>{row}</div>}
        renderCard={(card, index) => {
          const allowed = !done && cardLabel(card) === lesson.target;
          return <CardView card={card} active={selection === index} className={highlight(hullPractice && allowed && !interacted)}
            onClick={allowed ? () => { setSelection(selection === index ? null : index); setInteracted(true); } : undefined} />;
        }} />
      {!done && <div className="deploy-hand-feedback">
        <p className={'deploy-hand-hint' + (selection === null ? '' : ' is-selected')}>
          {selection === null ? 'Tap cards to select' : cardLabel(hand[selection])}
        </p>
        {counterstrike && <Log>{selection === null ? 0 : totalValue([hand[selection]])} / {board.turn.remaining} ({board.turn.remaining} required)</Log>}
      </div>}
    </section>;

  return <>
    {capture ? <div className="stack capture-preview">
      <EnemyPanel board={board} inspect={inspect} className="deploy-result"
        ship={<div className="capture-ship tour-highlight">{board.currentShip && <CardView card={board.currentShip} />}</div>} />
      <DeckPanel board={board} inspect={inspect} className="tutorial-compact-decks" />
    </div> : (hullIntro || (done && !scan && !repair && !counterstrike && !finalLesson)) &&
      <EnemyPanel board={board} inspect={inspect} className="deploy-result"
        target={(hullIntro === secondHighlight) ? 'hull' : 'battle-line'}
        ship={board.currentShip && <CardView card={board.currentShip} />}>
        <div className="deploy-played-cards">
          {board.turn.line.map((card, index) => <CardView key={index} card={card} />)}
        </div>
      </EnemyPanel>}
    {handPanel && (done ? <div className="stack scan-preview">
      {!finalLesson && <DeckPanel board={board} inspect={inspect} target={counterstrike ? 'scrap' : 'supply'}
        className={counterstrike ? 'tutorial-compact-decks' : ''} />}
      {handPanel}
    </div> : handPanel)}
    {choosingScrap && <DeckPanel board={board} inspect={inspect} className="tutorial-compact-decks"
      target={scrapOpen ? undefined : 'scrap'} scrapRef={scrap} onScrap={() => setScrapOpen(true)} />}
    {repair && done && <DeckPanel board={board} inspect={inspect} className="tutorial-compact-decks" target="supply-count" />}
    <section className="panel deploy-lesson">
      <div ref={scroll} className="deploy-lesson-scroll" tabIndex={0}>
        <div className="tutorial-welcome panel">
          <TrainingHeading title={`LEARN TO PLAY — ${step + 1} / ${lessons.length} — ${lesson.title}`} go={go} />
          <div className="deploy-lesson-copy">
            {(hullIntro ? hullCheckIntroduction : lesson.copy).split('\n\n').map(paragraph => <p key={paragraph}>{paragraph}</p>)}
          </div>
          {handPanel && !done && <p className="deploy-selection-prompt" hidden={selection !== null}>
            Choose {lesson.target} from your hand above
          </p>}
          {choosingScrap && <>
            <p className="deploy-selection-prompt">Systems Online — Choose both Scrap cards</p>
            {!scrapOpen ? <p>Tap the highlighted Scrap button above to choose your cards.</p> : <div ref={picker}>
              <PilePicker className="repair-scrap-picker" title="Return to Supply" cards={board.scrap}
                min={board.turn.repairCount} max={board.turn.repairCount} confirm={train} />
            </div>}
          </>}
          {finalLesson ? <>
            <Button ref={start} primary className="training-start-mission" onClick={newGame}>Start New Mission</Button>
            <Button onClick={menu}>Back to Main Menu</Button>
          </> : hullIntro ? <Button primary className="hull-check-next" onClick={showPractice}>Next</Button>
            : done && lesson.feedback && <>
              <p ref={feedback} tabIndex={-1} className="deploy-feedback">{lesson.feedback}</p>
              <Button primary onClick={() => go(step + 1)}>{step === 6 ? 'Next Step' : 'Next'}</Button>
            </>}
          <Button onClick={() => go(hullPractice ? step : step - 1)}>Previous</Button>
        </div>
        {handPanel && !done && <div className="panel deploy-action">
          <Button primary disabled={selection === null} onClick={() => { if (selection !== null) train([selection]); }}>
            {counterstrike ? 'Scrap Card(s)' : 'Deploy'}
          </Button>
        </div>}
      </div>
      <Button className="tutorial-skip" onClick={menu}>Skip</Button>
    </section>
  </>;
}
