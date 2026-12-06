const callsigns = [
  'Arden', 'Ash', 'Beck', 'Cass', 'Ellis', 'Hale', 'Juno', 'Kade', 'Mara',
  'Nash', 'Quinn', 'Reed', 'Rook', 'Rowan', 'Sable', 'Sloan', 'Tess', 'Vega',
];

export function availableCallsigns(taken: readonly string[]) {
  const occupied = new Set(taken.map(name => name.trim().toLowerCase()));
  return callsigns.filter(name => !occupied.has(name.toLowerCase()));
}
