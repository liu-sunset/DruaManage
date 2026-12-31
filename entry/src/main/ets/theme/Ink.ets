export const INK: string = 'Ma Shan Zheng';

export function packageArt(type: number): Resource {
  return type === 1 ? $r('app.media.ink_drop') :
    (type === 2 ? $r('app.media.ink_tube') : $r('app.media.ink_jar'));
}

let hideTimer: number = -1;

export function showNote(message: ResourceStr, duration: number = 2200): void {
  clearTimeout(hideTimer);
  AppStorage.setOrCreate<ResourceStr>('inkNote', message);
  hideTimer = setTimeout(() => {
    AppStorage.setOrCreate<ResourceStr>('inkNote', '');
  }, duration);
}
