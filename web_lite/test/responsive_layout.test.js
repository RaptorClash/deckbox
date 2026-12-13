import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const WEB_DIR = path.resolve(__dirname, '..');

test('Web-Lite Responsive Layout & Safe-Area Contracts', () => {
  const html = fs.readFileSync(path.join(WEB_DIR, 'index.html'), 'utf8');
  const styleCss = fs.readFileSync(path.join(WEB_DIR, 'css', 'style.css'), 'utf8');
  const cardsCss = fs.readFileSync(path.join(WEB_DIR, 'css', 'cards.css'), 'utf8');

  // Dynamic viewport height & viewport-fit=cover
  assert.match(html, /viewport-fit=cover/, 'index.html must enable viewport-fit=cover');
  assert.match(styleCss, /100dvh/, 'style.css must use 100dvh for mobile browser bars');

  // Safe-area insets across edges
  assert.match(styleCss, /safe-area-inset-top/, 'Header must respect safe-area-inset-top');
  assert.match(styleCss, /safe-area-inset-bottom/, 'Footer/Action areas must respect safe-area-inset-bottom');
  assert.match(styleCss, /safe-area-inset-left/, 'Horizontal bars must respect safe-area-inset-left');
  assert.match(styleCss, /safe-area-inset-right/, 'Horizontal bars must respect safe-area-inset-right');

  // Overflow protection on header and arena
  assert.match(styleCss, /min-width:\s*0/, 'Flex children must include min-width: 0 overflow guard');

  // Responsive breakpoints: narrow mobile, landscape mobile, tablet/desktop
  assert.match(styleCss, /@media\s*\(\s*max-width:\s*480px\s*\)/, 'Must define narrow mobile styles');
  assert.match(styleCss, /@media\s*\([^)]*max-height:\s*520px\)[\s\S]*?\(orientation:\s*landscape\)/i, 'Must define compact landscape phone layout');
  assert.match(styleCss, /@media\s*\(\s*min-width:\s*768px\s*\)/, 'Must define tablet/desktop layout');

  // Cards CSS must also adapt in landscape mode
  assert.match(cardsCss, /orientation:\s*landscape/i, 'cards.css must adapt card dimensions in landscape');

  // Fix ghost closed dialogs on mobile & enforce horizontal flex layout for hand & action bar
  assert.match(styleCss, /\.modal-dialog:not\(\[open\]\)\s*\{[^}]*display:\s*none/, 'Closed modal dialogs must stay hidden');
  assert.doesNotMatch(styleCss, /\.modal-dialog--wide\s*\{[^}]*display:\s*flex/, '.modal-dialog--wide must not force display:flex when closed');
  assert.match(styleCss, /\.hand-tray\s*\{[^}]*flex-direction:\s*row[^}]*flex-wrap:\s*nowrap/s, '.hand-tray must enforce single horizontal scrolling row');
  assert.match(styleCss, /\.action-bar\s*\{[^}]*flex-direction:\s*row[^}]*flex-wrap:\s*nowrap/s, '.action-bar must keep buttons side-by-side in one row');

  // Draw deck container in center table must also trigger draw on click
  const mainJs = fs.readFileSync(path.join(WEB_DIR, 'js', 'main.js'), 'utf8');
  assert.match(mainJs, /draw-deck-container[\s\S]*dispatchDrawCard\s*\(/, 'Clicking the center draw pile must call dispatchDrawCard()');
});
