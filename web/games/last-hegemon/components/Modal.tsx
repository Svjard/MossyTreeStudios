import { useLayoutEffect, useRef, type ReactNode } from 'react';
import { Button } from './Button.tsx';

export interface DialogContent {
  title: string;
  closeLabel?: string;
  content: ReactNode;
  footer?: ReactNode;
  layout?: 'header' | 'footer';
}

export function Modal({ title, children, onClose, footer, closeLabel = 'Close', layout = 'header' }: {
  closeLabel?: string;
  title: string; children: ReactNode; onClose: () => void; footer?: ReactNode; layout?: 'header' | 'footer';
}) {
  const dialog = useRef<HTMLDialogElement>(null);
  useLayoutEffect(() => {
    const element = dialog.current!;
    element.showModal();
    return () => element.close();
  }, []);
  const heading = <h2 id="dialog-title">{title}</h2>;
  const close = <Button onClick={onClose}>{closeLabel}</Button>;
  const actions = <div className="dialog-footer">{close}{footer}</div>;

  return <dialog ref={dialog} aria-labelledby="dialog-title" onCancel={event => {
    event.preventDefault();
    onClose();
  }}>
    <div className={layout === 'header' ? 'stack' : 'stack dialog-with-footer'}>
      {layout === 'header' ? <div className="row spread">{heading}{close}</div> : heading}
      {children}
      {layout !== 'header' && actions}
    </div>
  </dialog>;
}
