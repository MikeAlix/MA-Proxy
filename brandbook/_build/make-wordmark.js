const fs = require('fs');
const path = require('path');
const sharp = require('sharp');

const LOGOS = path.resolve(__dirname, '../../logos/variant-3-flow');
const PREFIX = process.env.WM_PREFIX || 'wordmark';

const roxyJson = JSON.parse(fs.readFileSync(path.join(__dirname, 'roxy.json'), 'utf8').replace(/^\uFEFF/, ''));
const ROXY = roxyJson.roxy;
const ROXY_D = ROXY.d;

// The A is the logo mark's A. The same geometry is reused for M and P so that
// all three initials share rounded caps, stroke weight, gradient and height.
const A_BASE_WIDTH = 568.08;
const A_BASE_HEIGHT = 682.56;
const A_BASE_CENTER_Y = 510.92;
const A_VISIBLE_HEIGHT = 185; // caps of the lower-case roxy are ~100, caps of Bahnschrift M are 142
const STROKE = 102 * 1.08 * (A_VISIBLE_HEIGHT / A_BASE_HEIGHT);
const A_VISIBLE_WIDTH = (A_BASE_WIDTH / A_BASE_HEIGHT) * A_VISIBLE_HEIGHT;
const TOP_VISIBLE = 75.315;
const BOTTOM_VISIBLE = 260.315;
const TOP = TOP_VISIBLE + STROKE / 2;
const BOTTOM = BOTTOM_VISIBLE - STROKE / 2;
const CAP_CENTER_Y = 60 + (36.82 + 178.81) / 2;

const LEFT = 411.63;
const M_WIDTH = 162;
const P_WIDTH = 114;
const GAP_MA = 30; // letter gap inside MA
const GAP_AP = Number(process.env.WM_GAP_AP || 60); // word gap between MA and Proxy (48 increased by 25%)
const GAP_PR = Number(process.env.WM_GAP_PR || 20); // P–roxy gap, slightly wider than the normal 10

function gradient(id, x1, x2) {
  return `<linearGradient id="${id}" gradientUnits="userSpaceOnUse" x1="${x1.toFixed(2)}" y1="0" x2="${x2.toFixed(2)}" y2="0">
      <stop offset="0" stop-color="#2F7BFF"/>
      <stop offset="0.48" stop-color="#3EDCFF"/>
      <stop offset="1" stop-color="#9B7BFF"/>
    </linearGradient>`;
}

function pathM(xLeft, width) {
  const x1 = xLeft + STROKE / 2;
  const x2 = xLeft + width - STROKE / 2;
  const xm = (x1 + x2) / 2;
  const valleyY = TOP + 0.78 * (BOTTOM - TOP);
  return `M ${x1.toFixed(2)} ${BOTTOM.toFixed(2)} L ${x1.toFixed(2)} ${TOP.toFixed(2)} L ${xm.toFixed(
    2,
  )} ${valleyY.toFixed(2)} L ${x2.toFixed(2)} ${TOP.toFixed(2)} L ${x2.toFixed(2)} ${BOTTOM.toFixed(2)}`;
}

function pathsP(xLeft, width) {
  const xs = xLeft + STROKE / 2;
  const xr = xLeft + width - STROKE / 2;
  const bowlBottom = TOP + 94;
  const r = 26;
  return {
    stem: `M ${xs.toFixed(2)} ${BOTTOM.toFixed(2)} L ${xs.toFixed(2)} ${TOP.toFixed(2)}`,
    bowl: `M ${xs.toFixed(2)} ${TOP.toFixed(2)} L ${(xr - r).toFixed(2)} ${TOP.toFixed(2)} A ${r} ${r} 0 0 1 ${xr.toFixed(
      2,
    )} ${(TOP + r).toFixed(2)} L ${xr.toFixed(2)} ${(bowlBottom - r).toFixed(2)} A ${r} ${r} 0 0 1 ${(
      xr - r
    ).toFixed(2)} ${bowlBottom.toFixed(2)} L ${xs.toFixed(2)} ${bowlBottom.toFixed(2)}`,
  };
}

function buildSvg(opts = {}) {
  const { dark = false, withBg = false } = opts;
  const mLeft = LEFT;
  const mRight = mLeft + M_WIDTH;
  const aLeft = mRight + GAP_MA;
  const aRight = aLeft + A_VISIBLE_WIDTH;
  const pLeft = aRight + GAP_AP;
  const pRight = pLeft + P_WIDTH;
  const roxyLeft = pRight + GAP_PR;
  const roxyOrigin = roxyLeft - ROXY.bounds[0];
  const roxyRight = roxyOrigin + ROXY.bounds[0] + ROXY.bounds[2];
  const textColor = dark ? '#FFFFFF' : '#0C1530';

  const aCenterX = aLeft + A_VISIBLE_WIDTH / 2;
  const aScale = A_VISIBLE_HEIGHT / A_BASE_HEIGHT;
  const aTransform = `translate(${aCenterX.toFixed(2)} ${CAP_CENTER_Y.toFixed(
    2,
  )}) scale(${aScale.toFixed(6)}) translate(-512 -${A_BASE_CENTER_Y}) translate(512 512) scale(1.08) translate(-512 -512)`;

  const mPath = pathM(mLeft, M_WIDTH);
  const pPaths = pathsP(pLeft, P_WIDTH);

  const group = `
  <defs>
    ${gradient('wmGradM', mLeft, mRight)}
    <linearGradient id="wmGradA" gradientUnits="userSpaceOnUse" x1="300" y1="776" x2="724" y2="776">
      <stop offset="0" stop-color="#2F7BFF"/>
      <stop offset="0.48" stop-color="#3EDCFF"/>
      <stop offset="1" stop-color="#9B7BFF"/>
    </linearGradient>
  </defs>
  <path d="${mPath}" fill="none" stroke="url(#wmGradM)" stroke-width="${STROKE.toFixed(
    2,
  )}" stroke-linecap="round" stroke-linejoin="round"/>
  <g transform="${aTransform}">
    <g fill="none" stroke="url(#wmGradA)" stroke-width="102" stroke-linecap="round" stroke-linejoin="round">
      <path d="M 300 776 L 512 246 L 724 776"/>
    </g>
    <path d="M 384 600 L 640 600" fill="none" stroke="#FFFFFF" stroke-width="96" stroke-linecap="round"/>
  </g>
  <g fill="none" stroke="${textColor}" stroke-width="${STROKE.toFixed(
    2,
  )}" stroke-linecap="round" stroke-linejoin="round">
    <path d="${pPaths.stem}"/>
    <path d="${pPaths.bowl}"/>
  </g>
  <g transform="translate(${roxyOrigin.toFixed(3)} 60)" fill="${textColor}">
    <path d="${ROXY_D}"/>
  </g>`;

  const pad = 20;
  const minX = LEFT;
  const maxX = roxyRight;
  const minY = TOP_VISIBLE;
  const maxY = Math.max(60 + ROXY.bounds[1] + ROXY.bounds[3], BOTTOM_VISIBLE);
  const vx = Math.round((minX - pad) * 100) / 100;
  const vy = Math.round((minY - pad) * 100) / 100;
  const vw = Math.round((maxX - minX + pad * 2) * 100) / 100;
  const vh = Math.round((maxY - minY + pad * 2) * 100) / 100;
  const viewBox = `${vx} ${vy} ${vw} ${vh}`;
  const bg = withBg ? `<rect x="${vx}" y="${vy}" width="${vw}" height="${vh}" fill="#070C22"/>` : '';
  const desc =
    'M и A — градиентные округлые штрихи в стиле знака «Поток», у A белая перекладина. P — округлая, одного цвета с roxy; roxy — Bahnschrift.';
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${vw}" height="${vh}" viewBox="${viewBox}">
<title>MA Proxy — текстовый логотип (${dark ? 'для тёмного фона' : 'для светлого фона'})</title>
<desc>${desc}</desc>
${bg}${group}
</svg>
`;
}

async function main() {
  const lightSvg = buildSvg({ dark: false });
  const darkSvg = buildSvg({ dark: true });
  const darkOnBgSvg = buildSvg({ dark: true, withBg: true });
  fs.writeFileSync(path.join(LOGOS, `${PREFIX}-light.svg`), lightSvg);
  fs.writeFileSync(path.join(LOGOS, `${PREFIX}-dark.svg`), darkSvg);

  const raster = (svg, factor = 2) =>
    svg.replace(/width="([\d.]+)" height="([\d.]+)"/, (_, w, h) => `width="${w * factor}" height="${h * factor}"`);
  await sharp(Buffer.from(raster(lightSvg)), { density: 72 })
    .png()
    .toFile(path.join(LOGOS, `${PREFIX}-light.png`));
  await sharp(Buffer.from(raster(darkSvg)), { density: 72 })
    .png()
    .toFile(path.join(LOGOS, `${PREFIX}-dark.png`));
  await sharp(Buffer.from(raster(darkOnBgSvg)), { density: 72 })
    .png()
    .toFile(path.join(LOGOS, `${PREFIX}-dark-on-bg.png`));

  const vb = lightSvg.match(/viewBox="([^"]+)"/)[1].split(' ').map(Number);
  const ratio = vb[3] / vb[2];
  const previewW = 1800;
  const panelH = 480;
  const previewH = panelH * 2;
  const padX = 170;
  const wmW = previewW - padX * 2;
  const wmH = Math.round(wmW * ratio);
  const lightUri = 'data:image/png;base64,' + fs.readFileSync(path.join(LOGOS, `${PREFIX}-light.png`)).toString('base64');
  const darkUri = 'data:image/png;base64,' + fs.readFileSync(path.join(LOGOS, `${PREFIX}-dark.png`)).toString('base64');
  const label = (y, value, fill) =>
    `<text x="80" y="${y}" font-family="Segoe UI, Arial, sans-serif" font-size="24" font-weight="600" fill="${fill}" letter-spacing="3">${value}</text>`;
  const preview = `<svg xmlns="http://www.w3.org/2000/svg" width="${previewW}" height="${previewH}" viewBox="0 0 ${previewW} ${previewH}">
<rect width="${previewW}" height="${panelH}" fill="#F4F7FF"/>
<rect y="${panelH}" width="${previewW}" height="${panelH}" fill="#070C22"/>
${label(50, 'СВЕТЛЫЙ ФОН', '#5B6A8A')}
<image x="${padX}" y="${85}" width="${wmW}" height="${wmH}" href="${lightUri}"/>
${label(panelH + 50, 'ТЁМНЫЙ ФОН', '#93A4CC')}
<image x="${padX}" y="${panelH + 85}" width="${wmW}" height="${wmH}" href="${darkUri}"/>
</svg>
`;
  await sharp(Buffer.from(preview), { density: 72 }).png().toFile(path.join(LOGOS, `${PREFIX}-preview.png`));
  console.log('wordmark viewBox:', vb.join(' '), 'PNG at 2x');
}

main().catch((e) => {
  console.error(e);
  process.exit(1);
});
