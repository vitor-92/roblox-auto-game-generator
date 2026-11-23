/**
 * Asks the creator to confirm, and waits for the answer.
 *
 * In the app, Tauri's dialog plugin replaces `window.confirm` with an
 * asynchronous one that returns a Promise: `if (!window.confirm(...)) return`
 * never stopped anything there, since a Promise is always truthy. In a plain
 * browser (demo mode, tests) `window.confirm` answers at once. Both go
 * through here.
 */
export async function confirmed(text: string): Promise<boolean> {
  const answer = window.confirm(text) as unknown as boolean | Promise<boolean>;
  return (await answer) === true;
}
