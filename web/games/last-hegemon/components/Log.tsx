import type { ReactNode } from 'react';

export function Log({ children }: { children?: ReactNode }) {
  return <p className="mission-log" role="status">{children}</p>;
}
