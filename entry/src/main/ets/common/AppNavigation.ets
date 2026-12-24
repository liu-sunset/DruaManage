/**
 * The navigation operations needed by entries on the home pane.
 * Keeping this small also lets local unit tests exercise destination switches.
 */
export interface RootNavigationStack {
  clear(animated?: boolean): void;

  pushPathByName(name: string, param: Object): void;
}

/**
 * A home-pane entry is a root destination, not a child of whichever page happens to be open.
 * Drop every old destination so reopening a page can never reuse a buried, invisible instance.
 */
export function openRootDestination(stack: RootNavigationStack, name: string, param: Object): void {
  stack.clear(false);
  stack.pushPathByName(name, param);
}
