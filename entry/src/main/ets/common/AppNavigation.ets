/** A tab is active only if its root is visible, never when an editor covers it. */
export function atRoot(index: number, paths: string[]): boolean {
  if (index === 0) {
    return paths.length === 0;
  }
  const names: string[] = ['', 'TodayMedication', 'Cabinet', 'Settings'];
  return paths.length === 1 && paths[0] === names[index];
}

/** Leave equal gutters around four touch targets and limit their spacing on wide tablets. */
export function journalButtonWidth(panelWidth: number): number {
  return Math.min(84, Math.max(52, (panelWidth - 32) / 4));
}
