/**
 * Web-Lite Pacing, Jump-In Ergonomics, Color Picker & Turn Timer Contracts
 * Command: node --test web_lite/test/pacing_timer_and_polish.test.js
 */

import { describe, it } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));

describe('Web-Lite Pacing, Jump-In, Color Wheel & Turn Timer', () => {
  it('1. Includes turn timer pill, live draw counter badge, and localized color picker title in index.html', () => {
    const html = fs.readFileSync(path.resolve(__dirname, '../index.html'), 'utf8');
    assert.match(html, /id="turn-timer-pill"/);
    assert.match(html, /id="turn-timer-text"/);
    assert.match(html, /id="draw-counter-badge"/);
    assert.match(html, /data-i18n="web_lite\.choose_color"/);
  });

  it('2. Handles TURN_TIMER_SYNC, uses console draw pacing (>= 200ms), and labels Jump-In button with card details', () => {
    const mainJs = fs.readFileSync(path.resolve(__dirname, '../js/main.js'), 'utf8');
    assert.match(mainJs, /TURN_TIMER_SYNC/, 'Must handle TURN_TIMER_SYNC events from host');
    assert.match(mainJs, /draw-counter-badge/, 'Must update live draw counter badge during multi-card draws');
    assert.match(mainJs, /i\s*\*\s*2[0-9]{2}/, 'Draw stagger delay should be console-paced (>= 200ms)');
    assert.match(mainJs, /⚡ Dazwischen!/, 'Jump-In button must show recognizable Jump-In prompt');
  });

  it('3. Styles large thumb-friendly Jump-In button, glossy color picker buttons, and timer states in CSS', () => {
    const styleCss = fs.readFileSync(path.resolve(__dirname, '../css/style.css'), 'utf8');
    assert.match(styleCss, /\.btn-react--jump[\s\S]*min-height:\s*4[8-9]px|min-height:\s*5[0-9]px/);
    assert.match(styleCss, /\.turn-timer-pill--danger/);
    assert.match(styleCss, /\.draw-counter-badge/);
    assert.match(styleCss, /\.btn-color-pick[\s\S]*height:\s*7[0-9]px/);
  });
});
