import { enemyStats, enemyRanks, ships, type Difficulty } from './rules.ts';

export const roleDescriptions = {
  Pilot: 'Evasive Maneuvers reduces a Counterstrike by 5.',
  Gunner: 'Alpha Strike adds 5 damage to a deployment.',
  Engineer: 'Salvage Run recovers up to 2 cards from Scrap.',
  Navigator: 'Plot Course reorders the top 4 cards of Supply.',
};

export function missionReference(difficulty: Difficulty): string {
  return `
    <h3>Turn sequence</h3>
    <p>Deploy, apply systems, and check Hull. If the enemy survives, cover Counterstrike by scrapping cards. Hold Fire skips to Counterstrike. Damage and Shields carry over to the next turn against that ship. Exact Hull damage captures the ship for Supply.</p>
    <h3>Systems and Drone tags</h3>
    <table>
      <thead><tr><th>Suit</th><th>On deployment</th><th>Drone tag</th></tr></thead>
      <tbody>
        <tr><th>♥ Repair</th><td>Return up to the attack value from Scrap to the bottom of Supply.</td><td>Return 1 Scrap after each Counterstrike.</td></tr>
        <tr><th>♦ Scan</th><td>Draw up to the attack value clockwise, skipping full hands.</td><td>Draw 1 before Counterstrike if there is room.</td></tr>
        <tr><th>♣ Overcharge</th><td>Double base attack damage.</td><td>Add 1 damage to later attacks.</td></tr>
        <tr><th>♠ Shields</th><td>Stack Shields equal to the attack value.</td><td>Reduce Counterstrike by 2.</td></tr>
      </tbody>
    </table>
    <h3>Enemy factions</h3>
    <p>Every faction blocks its matching suit system and jams matching Drone tags. EMP Disruption turns off suit immunity and the faction trait.</p>
    <ul>
      <li>♥ The Brood reduces Volley damage to one card’s base value.</li>
      <li>♦ The Syndicate blocks Scan through its suit immunity.</li>
      <li>♣ The Iron Dominion reduces damage from attacks other than Volleys by 3.</li>
      <li>♠ The Void Corsairs adds 2 Counterstrike damage per round, up to 10.</li>
    </ul>
    <h3>Special plays</h3>
    <ul>
      <li>Drones (Aces) are worth 1 and can link with one other card.</li>
      <li>Volleys use 2–4 number cards of the same rank and total at most 10.</li>
      <li>Deploy an EMP by itself to disrupt an enemy. Spend an EMP as an Emergency Pulse before payment to cancel a Counterstrike. Solo Reserve EMPs can also reboot your hand.</li>
      <li>Captured Vanguards, Commanders and Hegemons are worth 10, 15 and 20.</li>
    </ul>
    <h3>Specialists</h3>
    <p>Each specialist ability recharges when the crew defeats a ship.</p>
    <ul>${Object.entries(roleDescriptions).map(([role, description]) => '<li><strong>' + role + '</strong> · ' + description + '</li>').join('')}</ul>
    <h3>${difficulty} enemy stats</h3>
    <table>
      <thead><tr><th>Ship</th><th>Attack</th><th>Hull</th></tr></thead>
      <tbody>${enemyRanks.map(rank => '<tr><th>' + ships[rank] + '</th><td>' +
        enemyStats[difficulty][rank][0] + '</td><td>' + enemyStats[difficulty][rank][1] + '</td></tr>').join('')}</tbody>
    </table>
  `;
}
