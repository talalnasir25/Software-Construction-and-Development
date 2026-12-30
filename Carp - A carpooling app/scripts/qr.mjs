// Draws a QR code in the window: node scripts/qr.mjs <text>
// The colours are set here, so it can be scanned from dark and from light windows.
import { createRequire } from 'node:module';

const qrcode = createRequire(new URL('../backend/package.json', import.meta.url))('qrcode-generator');
const code = qrcode(0, 'L');
code.addData(process.argv[2]);
code.make();

const size = code.getModuleCount();
const border = 3;
const isDark = (row, column) => row >= 0 && column >= 0 && row < size && column < size && code.isDark(row, column);

// One character shows two squares: the text colour is the upper one, the background the lower one.
const black = [0, 0, 0].join(';');
const white = [255, 255, 255].join(';');
for (let row = -border; row < size + border; row += 2) {
  let line = '';
  for (let column = -border; column < size + border; column++) {
    const upper = isDark(row, column) ? black : white;
    const lower = isDark(row + 1, column) ? black : white;
    line += `\x1b[38;2;${upper}m\x1b[48;2;${lower}m\u2580`;
  }
  console.log(`  ${line}\x1b[0m`);
}
