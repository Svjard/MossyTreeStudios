import { forwardRef, type ComponentProps } from 'react';

export const Button = forwardRef<HTMLButtonElement, ComponentProps<'button'> & { primary?: boolean }>(
  function Button({ primary, className, ...props }, ref) {
    return <button type="button" ref={ref} {...props} className={[primary && 'primary', className].filter(Boolean).join(' ')} />;
  },
);
