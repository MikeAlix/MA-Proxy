const fs = require('fs');
const path = require('path');

const ROOT = path.resolve(__dirname, '..');
const ASSETS = path.join(ROOT, 'assets');
const LOGOS = path.resolve(__dirname, '../../logos/variant-3-flow');

const W = 2400;
const H = 1350;

const META = JSON.parse(fs.readFileSync(path.join(ASSETS, 'meta.json'), 'utf8'));

const FONT = 'Segoe UI, Arial, sans-serif';
const LOGO_FONT = "Bahnschrift, 'Segoe UI', Arial, sans-serif";
const MONO_FONT = 'Consolas, monospace';

const C = {
  dark: '#070C22',
  panel: '#0E1737',
  panelDeep: '#0B1233',
  light: '#F4F7FF',
  white: '#FFFFFF',
  ink: '#0C1530',
  brand: '#316BFF',
  blue: '#2F7BFF',
  cyan: '#3EDCFF',
  iris: '#9B7BFF',
  mutedLight: '#5B6A8A',
  mutedDark: '#93A4CC',
  faintDark: '#7F8FB5',
  lineLight: '#D8E0F0',
  lineDark: '#FFFFFF1A',
  red: '#E5484D',
  yellow: '#FFC83D',
};

const uriCache = new Map();
function fileUri(file) {
  if (!uriCache.has(file)) {
    uriCache.set(file, 'data:image/png;base64,' + fs.readFileSync(file).toString('base64'));
  }
  return uriCache.get(file);
}
const assetUri = (name) => fileUri(path.join(ASSETS, name));
const sourceUri = (name) => fileUri(path.join(LOGOS, name));

function esc(value) {
  return String(value)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;');
}

function text(x, y, value, size = 28, weight = 400, fill = '#FFFFFF', extra = '', font = FONT) {
  return `<text x="${x}" y="${y}" font-family="${font}" font-size="${size}" font-weight="${weight}" fill="${fill}"${
    extra ? ' ' + extra : ''
  }>${esc(value)}</text>`;
}

function rect(x, y, w, h, opts = {}) {
  const { fill = 'none', rx = 0, stroke = null, sw = 1, opacity = null, extra = '' } = opts;
  return `<rect x="${x}" y="${y}" width="${w}" height="${h}"${rx ? ` rx="${rx}"` : ''} fill="${fill}"${
    stroke ? ` stroke="${stroke}" stroke-width="${sw}"` : ''
  }${opacity !== null ? ` opacity="${opacity}"` : ''}${extra ? ' ' + extra : ''}/>`;
}

function line(x1, y1, x2, y2, stroke, sw = 2, extra = '') {
  return `<line x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}" stroke="${stroke}" stroke-width="${sw}"${
    extra ? ' ' + extra : ''
  }/>`;
}

function img(name, x, y, w, h, extra = '', source = false) {
  const uri = source ? sourceUri(name) : assetUri(name);
  return `<image x="${x}" y="${y}" width="${w}" height="${h}" preserveAspectRatio="xMidYMid meet" href="${uri}"${
    extra ? ' ' + extra : ''
  }/>`;
}

// Place an asset inside a box while preserving its aspect ratio.
function fit(name, cx, cy, maxW, maxH, extra = '') {
  const m = META[name];
  const scale = Math.min(maxW / m.width, maxH / m.height);
  const w = m.width * scale;
  const h = m.height * scale;
  return img(name, cx - w / 2, cy - h / 2, w, h, extra);
}

const GRAD_DEFS = `
    <linearGradient id="gMain" x1="0" y1="0" x2="1" y2="0">
      <stop offset="0" stop-color="#2F7BFF"/>
      <stop offset="0.48" stop-color="#3EDCFF"/>
      <stop offset="1" stop-color="#9B7BFF"/>
    </linearGradient>`;

function svgOpen() {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">`;
}

function header(kicker, title, subtitle, dark) {
  return `
  <circle cx="146" cy="143" r="7" fill="url(#gMain)"/>
  ${text(166, 151, kicker, 24, 700, dark ? '#6FE1FF' : C.brand, 'letter-spacing="3.5"')}
  ${text(140, 252, title, 78, 700, dark ? '#F5F8FF' : C.ink)}
  ${text(140, 306, subtitle, 30, 400, dark ? C.mutedDark : C.mutedLight)}`;
}

function footer(page, total, dark) {
  return `
  ${line(140, 1276, 2260, 1276, dark ? C.lineDark : C.lineLight, 2)}
  ${text(140, 1312, 'MA Proxy — мини-бренд-бук · v1.0', 21, 400, dark ? C.faintDark : '#6A7794')}
  ${text(2260, 1312, `${String(page).padStart(2, '0')} / ${String(total).padStart(2, '0')}`, 21, 400, dark ? C.faintDark : '#6A7794', 'text-anchor="end"')}`;
}

function lightBg() {
  return `<rect width="${W}" height="${H}" fill="${C.light}"/>`;
}

module.exports = {
  ROOT,
  ASSETS,
  LOGOS,
  W,
  H,
  META,
  FONT,
  LOGO_FONT,
  MONO_FONT,
  C,
  esc,
  text,
  rect,
  line,
  img,
  fit,
  GRAD_DEFS,
  svgOpen,
  header,
  footer,
  lightBg,
  assetUri,
  sourceUri,
};
