import type { Card, Rank } from '../logic/rules.ts';

export const assetUrls = import.meta.glob<string>('./*.{png,mp3,wav}', {
  eager: true, query: '?url', import: 'default',
});

export const asset = (name: string) => assetUrls['./' + name];

export const cardSheets: Record<Rank, string> = {
  '2': 'Two', '3': 'Three', '4': 'Four', '5': 'Five', '6': 'Six', '7': 'Seven',
  '8': 'Eight', '9': 'Nine', '10': 'Ten', A: 'Ace', J: 'Jack', Q: 'Queen', K: 'King', EMP: 'EMP',
};

export const sheetSuits = ['♦', '♠', '♥', '♣'] as const;
export function cardFrame(card: Card): number {
  const suit = card.rank === 'EMP' ? (card.copy === 2 ? '♠' : '♦') : card.suit;
  return sheetSuits.indexOf(suit);
}

export function cardLabel(card: Card): string {
  return card.rank === 'EMP' ? 'EMP' : card.rank + card.suit;
}
