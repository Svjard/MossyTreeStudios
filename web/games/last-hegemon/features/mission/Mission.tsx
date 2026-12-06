import { useState } from 'react';
import { DeckPanel, EnemyPanel, type Inspect } from '../../components/BoardPanels.tsx';
import { Button } from '../../components/Button.tsx';
import { CardView } from '../../components/CardView.tsx';
import { Hand } from '../../components/Hand.tsx';
import { Log } from '../../components/Log.tsx';
import type { DialogContent } from '../../components/Modal.tsx';
import { PilePicker } from '../../components/PilePicker.tsx';
import { hasHumanReaction, isTerminal, type AiPlayback, type BoardAction, type DamageImpact } from '../../logic/mission.ts';
import {
  attackError, canHold, canUseRole, currentHand, deploy, evade,
  failCounterstrike, hold, pay, plotCourse, pulse, reboot, repair, salvage,
  totalValue, type Board,
} from '../../logic/rules.ts';
import { AiTurnPlayback } from './AiTurnPlayback.tsx';
import { AttackPreview } from './AttackPreview.tsx';
import { EnemyStage } from './EnemyStage.tsx';
import { missionReference } from './reference.ts';
import { SupplyOrder } from './SupplyOrder.tsx';

export function MissionNavigation({ menu, save, openDialog, closeDialog }: {
  menu: () => void; save: () => void;
  openDialog: (content: DialogContent) => void; closeDialog: () => void;
}) {
  return <nav className="row mission-navigation" aria-label="Mission navigation">
    <Button onClick={save}>Save Game</Button>
    <Button onClick={() => openDialog({
      title: 'Abort Mission?',
      layout: 'footer',
      closeLabel: 'Cancel',
      content: <p>Unsaved mission progress will be lost.</p>,
      footer: <Button className="leave-mission" onClick={() => { closeDialog(); menu(); }}>Leave Mission</Button>,
    })}>Main Menu</Button>
  </nav>;
}

export function Mission({ board, status, inspect, act, openDialog, closeDialog, menu, playback, showingPreview, impact }: {
  board: Board; status: string; inspect: Inspect; act: (action: BoardAction) => boolean;
  playback?: AiPlayback; showingPreview: boolean; impact?: DamageImpact;
  openDialog: (content: DialogContent) => void; closeDialog: () => void; menu: () => void;
}) {
  const { turn, crew, currentShip } = board;
  const activeSeat = playback?.move.seat ?? turn.seat;
  const terminal = isTerminal(board);
  const target = impact?.target ?? currentShip;
  const waitingForHandoff = Boolean(playback && !showingPreview && turn.seat === 0);
  const showCombatMessage = turn.phase !== 'counterstrike' && turn.phase !== 'repair' && turn.phase !== 'tag_repair' && !playback;
  const message = [status, showCombatMessage ? turn.message : ''].filter(Boolean).join('\n');

  return <section className="mission-board stack">
    {terminal && <div className="row spread">
      <h2>{turn.phase === 'won' ? 'Victory' : 'Mission lost'}</h2>
      <Button onClick={menu}>Main Menu</Button>
    </div>}
    <div className="battle-table">
      <EnemyPanel board={board} inspect={inspect}
        ship={target && <EnemyStage target={target} impact={impact} />}>
        {playback && <AiTurnPlayback playback={playback} preview={showingPreview} />}
      </EnemyPanel>
      <DeckPanel board={board} inspect={inspect} />
      <section className="panel stack crew-panel">
        <h3>Crew</h3>
        <ul>{crew.map((member, seat) => <li key={seat} aria-current={seat === activeSeat ? true : undefined}>
          <strong>{member.callsign}</strong>
          <span className="muted">{member.role} - {member.hand.length} cards</span>
        </li>)}</ul>
      </section>
    </div>
    {terminal ? <>
      <p>{turn.captures} Perfect Captures.</p>
      {message && <section className="panel stack turn-panel"><Log>{message}</Log></section>}
    </> : <MissionTurn board={board} message={message} act={act} openDialog={openDialog} closeDialog={closeDialog}
      waitingForHandoff={waitingForHandoff} />}
  </section>;
}

function MissionTurn({ board, message, act, openDialog, closeDialog, waitingForHandoff }: {
  board: Board; message: string; act: (action: BoardAction) => boolean;
  waitingForHandoff: boolean;
  openDialog: (content: DialogContent) => void; closeDialog: () => void;
}) {
  const { turn, crew } = board;
  const [selected, setSelected] = useState<number[]>([]);
  const manual = turn.seat === 0;
  const hand = crew[0].hand;
  const deploying = turn.phase === 'deploy';
  const counterstrike = turn.phase === 'counterstrike';
  const canSelect = manual && !waitingForHandoff && (deploying || counterstrike);
  const cards = selected.map(index => hand[index]);
  const value = totalValue(cards);
  const issue = deploying && attackError(cards);
  const isEMP = cards[0]?.rank === 'EMP';
  const emp = hand.findIndex(card => card.rank === 'EMP');
  const reaction = hasHumanReaction(board);
  const repairing = turn.phase === 'repair' || turn.phase === 'tag_repair';

  function finish(action: BoardAction) {
    if (!act(action)) return;
    setSelected([]);
    return true;
  }

  function toggle(index: number) {
    setSelected(previous => previous.includes(index) ? previous.filter(value => value !== index) : [...previous, index]);
  }

  function useEvasiveManeuvers() {
    if (!act(next => evade(next, 0))) return;
    if (turn.remaining <= 5) setSelected([]);
  }

  function openSalvage() {
    openDialog({
      title: 'Salvage Run',
      content: <PilePicker title="Recover cards" cards={board.scrap} min={1} max={Math.min(2, board.handLimit - hand.length)}
        confirm={indices => { if (finish(next => salvage(next, indices))) closeDialog(); }} />,
    });
  }

  function openSupply() {
    openDialog({
      title: 'Plot Course',
      content: <SupplyOrder board={board} confirm={order => { if (finish(next => plotCourse(next, order))) closeDialog(); }} />,
    });
  }

  return <>
    <fieldset className="panel hand-panel">
      <legend>Your hand — {hand.length} / {board.handLimit}</legend>
      <Hand key={turn.phase + ':' + turn.seat + ':' + hand.map(card => card.rank + card.suit).join(',')}
        cards={hand} gridClass="cards" renderCard={(card, index) =>
          <CardView card={card} active={selected.includes(index)} onClick={canSelect ? () => toggle(index) : undefined} />} />
      {hand.length === 0 && <p className="muted">Your hand is empty.</p>}
    </fieldset>
    {!waitingForHandoff && <section className="panel stack turn-panel">
      <div className="turn-header">
        <strong>Current Player: {crew[turn.seat].callsign}</strong>
        <Button className="mission-reference" aria-label="Mission Reference" aria-haspopup="dialog" onClick={() => openDialog({
          title: 'Mission Reference',
          content: <div className="stack" dangerouslySetInnerHTML={{ __html: missionReference(board.difficulty) }} />,
        })}>?</Button>
      </div>
      {manual && counterstrike && <Log>Counterstrike · Scrap value {value}/{turn.remaining}</Log>}
      {message && <Log>{message}</Log>}
      {canSelect && deploying && (issue ? <Log>{issue}</Log> : <AttackPreview board={board} cards={cards} />)}
      {manual && repairing && <>
        <p><strong>{turn.phase === 'tag_repair' ? 'Repair Drone' : 'Repair'}</strong> · Select {turn.repairCount} from Scrap.</p>
        <PilePicker key={turn.phase} title="Return to Supply" cards={board.scrap}
          min={turn.repairCount} max={turn.repairCount} confirm={indices => finish(next => repair(next, indices))} />
      </>}
      {!manual && counterstrike && <p className="muted">{crew[turn.seat].callsign} owes {turn.remaining}.{reaction && ' You can help.'}</p>}
      <div className="row turn-actions">
        {canSelect && <Button primary disabled={deploying ? Boolean(issue) : !cards.length || value < turn.remaining}
          onClick={() => finish(next => deploying ? deploy(next, selected) : pay(next, selected))}>
          {deploying ? 'Deploy' : 'Scrap cards'}
        </Button>}
        {manual && deploying && <>
          <Button disabled={!canHold(board)} onClick={() => finish(hold)}>Hold Fire</Button>
          {canUseRole(board, 0, 'Gunner') && <Button disabled={Boolean(issue) || isEMP}
            onClick={() => finish(next => deploy(next, selected, true))}>Alpha Strike +5</Button>}
          {canUseRole(board, 0, 'Engineer') && board.scrap.length > 0 && hand.length < board.handLimit &&
            <Button onClick={openSalvage}>Salvage Run</Button>}
          {canUseRole(board, 0, 'Navigator') && board.supply.length > 0 && <Button onClick={openSupply}>Plot Course</Button>}
        </>}
        {counterstrike && <>
          {canUseRole(board, 0, 'Pilot') && <Button onClick={useEvasiveManeuvers}>Evasive Maneuvers -5</Button>}
          {!turn.paid && emp >= 0 && <Button onClick={() => finish(next => pulse(next, 0, emp))}>Emergency Pulse</Button>}
          {!turn.paid && board.reserve.length > 0 &&
            <Button onClick={() => finish(next => pulse(next, 0, 0, true))}>Reserve EMP — Emergency Pulse</Button>}
          {manual && totalValue(currentHand(board)) < turn.remaining &&
            <Button onClick={() => finish(failCounterstrike)}>Accept defeat</Button>}
        </>}
        {manual && board.reserve.length > 0 && (deploying || (counterstrike && !turn.paid)) &&
          <Button onClick={() => finish(reboot)}>Reserve EMP — Reboot</Button>}
      </div>
    </section>}
  </>;
}
