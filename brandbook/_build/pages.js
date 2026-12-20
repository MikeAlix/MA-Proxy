const {
  W,
  H,
  META,
  FONT,
  LOGO_FONT,
  C,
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
} = require('./helpers');

const wrap = (inner, defs = '') =>
  `${svgOpen()}<defs>${GRAD_DEFS}${defs}</defs>${inner}</svg>`;

/* ------------------------------------------------------------------ */
/* 01 · Cover                                                          */
/* ------------------------------------------------------------------ */

function pageCover() {
  const defs = `
    <radialGradient id="coverBlue" cx="0.74" cy="0.42" r="0.58">
      <stop offset="0" stop-color="#2F7BFF" stop-opacity="0.42"/>
      <stop offset="0.5" stop-color="#2F7BFF" stop-opacity="0.13"/>
      <stop offset="1" stop-color="#2F7BFF" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="coverCyan" cx="0.9" cy="0.74" r="0.38">
      <stop offset="0" stop-color="#3EDCFF" stop-opacity="0.2"/>
      <stop offset="1" stop-color="#3EDCFF" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="coverViolet" cx="0.08" cy="0.95" r="0.42">
      <stop offset="0" stop-color="#7B5CFF" stop-opacity="0.18"/>
      <stop offset="1" stop-color="#7B5CFF" stop-opacity="0"/>
    </radialGradient>`;
  const inner = `
  <rect width="${W}" height="${H}" fill="${C.dark}"/>
  <rect width="${W}" height="${H}" fill="url(#coverBlue)"/>
  <rect width="${W}" height="${H}" fill="url(#coverCyan)"/>
  <rect width="${W}" height="${H}" fill="url(#coverViolet)"/>

  <g fill="none">
    <circle cx="1820" cy="670" r="430" stroke="url(#gMain)" stroke-width="3" opacity="0.28"/>
    <circle cx="1820" cy="670" r="560" stroke="url(#gMain)" stroke-width="2.5" opacity="0.14"/>
    <circle cx="1820" cy="670" r="690" stroke="url(#gMain)" stroke-width="2.5" opacity="0.07"/>
  </g>

  <circle cx="151" cy="231" r="7" fill="url(#gMain)"/>
  ${text(172, 240, 'БРЕНД-БУК · ВЕРСИЯ 1.0', 26, 700, '#6FE1FF', 'letter-spacing="4"')}
  ${text(134, 512, 'Поток', 236, 700, 'url(#gMain)')}
  ${text(144, 606, 'Айдентика MA Proxy', 56, 600, '#FFFFFF')}
  ${text(146, 666, 'Max Anonim Proxy · направление «Поток»', 30, 400, C.mutedDark)}
  ${line(146, 706, 640, 706, '#FFFFFF24', 2)}

  ${img('lockup-dark-transparent.png', 110, 756, 860, 295.625)}
  ${text(146, 1094, 'Приватность · Скорость · Простота', 26, 400, C.faintDark, 'letter-spacing="1.5"')}

  ${img('icon-1024.png', 1480, 330, 680, 680, '', true)}

  ${footer(1, 8, true)}`;
  return wrap(inner, defs);
}

/* ------------------------------------------------------------------ */
/* 02 · Idea                                                           */
/* ------------------------------------------------------------------ */

function pageIdea() {
  const defs = `
    <radialGradient id="ideaGlow" cx="0.76" cy="0.3" r="0.55">
      <stop offset="0" stop-color="#2F7BFF" stop-opacity="0.33"/>
      <stop offset="0.55" stop-color="#2F7BFF" stop-opacity="0.08"/>
      <stop offset="1" stop-color="#2F7BFF" stop-opacity="0"/>
    </radialGradient>`;
  let cards = '';
  const pillars = [
    {
      n: '01',
      title: 'Приватность',
      lines: ['Anonim — в имени и в знаке.', 'A как точка входа в защищённый маршрут.'],
    },
    {
      n: '02',
      title: 'Скорость',
      lines: ['Градиент и движение вверх:', 'данные идут без лишних остановок.'],
    },
    {
      n: '03',
      title: 'Простота',
      lines: ['Одна буква, один силуэт.', 'Знак читается с первого взгляда.'],
    },
  ];
  const cardW = 685;
  const xs = [140, 857.5, 1575];
  pillars.forEach((p, i) => {
    const x = xs[i];
    const tx = x + 32;
    cards += `
  ${rect(x, 880, cardW, 300, { fill: C.panel, rx: 32, stroke: '#FFFFFF18', sw: 2 })}
  ${rect(tx, 914, 64, 6, { fill: 'url(#gMain)', rx: 3 })}
  ${text(tx, 964, p.n, 28, 700, '#6FE1FF', 'letter-spacing="1.5"')}
  ${text(tx, 1018, p.title, 38, 700, '#F5F8FF')}
  ${text(tx, 1064, p.lines[0], 25, 400, '#A9B8DC')}
  ${text(tx, 1098, p.lines[1], 25, 400, '#A9B8DC')}`;
  });
  const inner = `
  <rect width="${W}" height="${H}" fill="${C.dark}"/>
  <rect width="${W}" height="${H}" fill="url(#ideaGlow)"/>
  ${header(
    '01 · ИДЕЯ',
    'Поток — это движение',
    'Одна буква, чистый маршрут и градиент, который ведёт вперёд.',
    true,
  )}

  ${text(140, 398, 'MA Proxy — простой клиент для Windows, который убирает', 32, 400, '#C9D6F2')}
  ${text(140, 444, 'лишние шаги между пользователем и сетью. В основе знака —', 32, 400, '#C9D6F2')}
  ${text(140, 490, 'буква A: первая буква Anonim и главный герой композиции.', 32, 400, '#C9D6F2')}

  ${text(140, 610, 'ХАРАКТЕР', 22, 600, C.faintDark, 'letter-spacing="3"')}
  ${rect(140, 634, 260, 64, { fill: C.panel, rx: 32, stroke: '#FFFFFF1A', sw: 2 })}
  ${text(270, 676, 'технологичный', 24, 500, '#DCE6FF', 'text-anchor="middle"')}
  ${rect(416, 634, 205, 64, { fill: C.panel, rx: 32, stroke: '#FFFFFF1A', sw: 2 })}
  ${text(518.5, 676, 'уверенный', 24, 500, '#DCE6FF', 'text-anchor="middle"')}
  ${rect(637, 634, 152, 64, { fill: C.panel, rx: 32, stroke: '#FFFFFF1A', sw: 2 })}
  ${text(713, 676, 'лёгкий', 24, 500, '#DCE6FF', 'text-anchor="middle"')}

  ${rect(1650, 350, 490, 490, { fill: '#0B1435', rx: 56, stroke: '#FFFFFF1A', sw: 2 })}
  ${img('icon-512.png', 1695, 395, 400, 400)}
  ${cards}
  ${footer(2, 8, true)}`;
  return wrap(inner, defs);
}

/* ------------------------------------------------------------------ */
/* 03 · Logo                                                           */
/* ------------------------------------------------------------------ */

function pageLogo() {
  const inner = `
  ${lightBg()}
  ${header(
    '02 · ЛОГОТИП',
    'Основа знака',
    'Буква A — герой. Градиент, белая перекладина и тёмная плитка — три узнаваемых элемента.',
    false,
  )}

  ${rect(140, 350, 1180, 660, { fill: C.dark, rx: 48 })}
  ${text(190, 405, 'ОСНОВНАЯ ВЕРСИЯ · ТЁМНЫЙ ФОН', 21, 600, '#7F8FB5', 'letter-spacing="2"')}
  ${img('lockup-dark-transparent.png', 250, 515, 960, 330)}

  ${text(140, 1055, 'Основной горизонтальный логотип', 28, 600, C.ink)}
  ${text(140, 1092, 'Иконка + словесный знак + расшифровка имени', 23, 400, C.mutedLight)}

  ${rect(1370, 350, 890, 310, { fill: C.white, rx: 32, stroke: '#DEE6F4', sw: 2 })}
  ${img('icon-512.png', 1410, 393, 224, 224)}
  ${text(1674, 438, 'Иконка приложения', 34, 700, C.ink)}
  ${text(1674, 482, 'A на тёмной плитке', 24, 400, C.mutedLight)}
  ${text(1674, 530, '16–256 px', 24, 600, C.brand)}
  ${text(1674, 568, 'SVG · PNG · ICO', 22, 400, C.mutedLight)}

  ${rect(1370, 680, 890, 330, { fill: C.white, rx: 32, stroke: '#DEE6F4', sw: 2 })}
  ${text(1410, 728, 'СВЕТЛАЯ ВЕРСИЯ', 21, 600, C.mutedLight, 'letter-spacing="2"')}
  ${img('lockup-light.png', 1455, 742, 720, 247.5)}

  <circle cx="146" cy="1138" r="7" fill="url(#gMain)"/>
  ${text(168, 1148, 'A — главный герой', 27, 600, C.ink)}
  ${text(168, 1186, 'Одна буква, без лишних символов.', 23, 400, C.mutedLight)}

  <circle cx="866" cy="1138" r="7" fill="url(#gMain)"/>
  ${text(888, 1148, 'Градиент — движение', 27, 600, C.ink)}
  ${text(888, 1186, '#2F7BFF → #3EDCFF → #9B7BFF', 23, 400, C.mutedLight)}

  <circle cx="1586" cy="1138" r="7" fill="url(#gMain)"/>
  ${text(1608, 1148, 'Белая перекладина', 27, 600, C.ink)}
  ${text(1608, 1186, 'Фокус и «чистый маршрут».', 23, 400, C.mutedLight)}

  ${footer(3, 8, false)}`;
  return wrap(inner);
}

/* ------------------------------------------------------------------ */
/* 04 · Clear space and minimum sizes                                  */
/* ------------------------------------------------------------------ */

function pageSpace() {
  const TRIM_W = 1173;
  const TRIM_H = 300;
  const lw = 800;
  const lh = (lw * TRIM_H) / TRIM_W;
  const lockX = lh / 4;
  const lcx = 1735;
  const lcy = 692;

  const iconSize = 320;
  const iconX = 40;
  const icx = 655;
  const icy = 690;
  const itop = icx - iconSize / 2;
  const iy = icy - iconSize / 2;

  const sizeRow = [64, 48, 32, 24, 16];
  let minIcons = '';
  let sx = 190;
  for (const s of sizeRow) {
    minIcons += `${img(`icon-${s}.png`, sx, 1100 - s / 2, s, s)}
  ${text(sx + s / 2, 1176, String(s), 21, 400, C.mutedLight, 'text-anchor="middle"')}
`;
    sx += s + 36;
  }

  const inner = `
  ${lightBg()}
  ${header(
    '03 · ОХРАННОЕ ПОЛЕ',
    'Воздух вокруг знака',
    'Свободная зона защищает логотип от соседей. Размер X зависит от версии знака.',
    false,
  )}

  ${rect(140, 350, 1030, 600, { fill: C.white, rx: 32, stroke: '#DEE6F4', sw: 2 })}
  ${text(190, 406, 'Иконка', 30, 700, C.ink)}
  ${text(190, 446, 'X = 1/8 ширины иконки', 23, 400, C.mutedLight)}
  ${rect(itop - iconX, iy - iconX, iconSize + 2 * iconX, iconSize + 2 * iconX, {
    fill: 'none',
    rx: 10,
    stroke: '#96A6CB',
    sw: 3,
    extra: 'stroke-dasharray="12 10"',
  })}
  ${img('icon-512.png', itop, iy, iconSize, iconSize)}
  ${text(icx, iy - 8, 'X', 26, 700, C.brand, 'text-anchor="middle"')}
  ${text(itop - iconX / 2, icy + 9, 'X', 26, 700, C.brand, 'text-anchor="middle"')}
  ${text(icx, 928, 'Со всех сторон — не меньше X.', 22, 400, C.mutedLight, 'text-anchor="middle"')}

  ${rect(1210, 350, 1050, 600, { fill: C.white, rx: 32, stroke: '#DEE6F4', sw: 2 })}
  ${text(1260, 406, 'Горизонтальный логотип', 30, 700, C.ink)}
  ${text(1260, 446, 'X = 1/4 высоты иконки', 23, 400, C.mutedLight)}
  ${rect(lcx - lw / 2 - lockX, lcy - lh / 2 - lockX, lw + 2 * lockX, lh + 2 * lockX, {
    fill: 'none',
    rx: 10,
    stroke: '#96A6CB',
    sw: 3,
    extra: 'stroke-dasharray="12 10"',
  })}
  ${img('lockup-light-trim.png', lcx - lw / 2, lcy - lh / 2, lw, lh)}
  ${text(lcx, lcy - lh / 2 - lockX / 2 + 9, 'X', 26, 700, C.brand, 'text-anchor="middle"')}
  ${text(lcx - lw / 2 - lockX / 2, lcy + 9, 'X', 26, 700, C.brand, 'text-anchor="middle"')}
  ${text(lcx, 928, 'Логотип не подходит к краю ближе, чем на X.', 22, 400, C.mutedLight, 'text-anchor="middle"')}

  ${rect(140, 980, 2120, 250, { fill: C.white, rx: 32, stroke: '#DEE6F4', sw: 2 })}
  ${text(190, 1034, 'Минимальные размеры', 30, 700, C.ink)}
  ${minIcons}
  ${text(610, 1074, 'Иконка — от 16 px.', 26, 600, C.ink)}
  ${text(610, 1110, 'В трее и фавиконе — только иконка.', 22, 400, C.mutedLight)}

  ${text(1450, 1032, 'Горизонтальный логотип — от 320 px', 28, 600, C.ink)}
  ${img('lockup-light-trim.png', 1450, 1055, 320, (320 * TRIM_H) / TRIM_W)}
  ${text(1450, 1182, 'по ширине, без охранного поля', 20, 400, C.mutedLight)}

  ${footer(4, 8, false)}`;
  return wrap(inner);
}

/* ------------------------------------------------------------------ */
/* 05 · Color                                                          */
/* ------------------------------------------------------------------ */

function pageColor() {
  const defs = `
    <radialGradient id="colorGlow" cx="0.5" cy="1.02" r="0.6">
      <stop offset="0" stop-color="#2F7BFF" stop-opacity="0.2"/>
      <stop offset="1" stop-color="#2F7BFF" stop-opacity="0"/>
    </radialGradient>`;
  const swatches = [
    { name: 'Midnight', hex: '#070C22', rgb: '7 · 12 · 34', use: 'Основной фон' },
    { name: 'Deep Navy', hex: '#0B1544', rgb: '11 · 21 · 68', use: 'Плитка · нижняя часть' },
    { name: 'Electric Blue', hex: '#2F7BFF', rgb: '47 · 123 · 255', use: 'Градиент A · 0%' },
    { name: 'Cyan', hex: '#3EDCFF', rgb: '62 · 220 · 255', use: 'Градиент A · 48%' },
    { name: 'Iris', hex: '#9B7BFF', rgb: '155 · 123 · 255', use: 'Градиент A · 100%' },
    { name: 'Brand Blue', hex: '#316BFF', rgb: '49 · 107 · 255', use: 'A в словесном знаке' },
    { name: 'Ice', hex: '#F4F7FF', rgb: '244 · 247 · 255', use: 'Светлый фон' },
    { name: 'Ink', hex: '#0C1530', rgb: '12 · 21 · 48', use: 'Текст на светлом' },
  ];
  let sw = '';
  swatches.forEach((s, i) => {
    const col = i % 4;
    const row = Math.floor(i / 4);
    const x = 140 + col * 538;
    const y = 590 + row * 286;
    sw += `
  ${rect(x, y, 506, 140, { fill: s.hex, rx: 24, stroke: '#FFFFFF2B', sw: 2 })}
  ${text(x, y + 184, s.name, 27, 600, '#F5F8FF')}
  ${text(x, y + 216, `${s.hex} · RGB ${s.rgb}`, 20, 400, C.mutedDark)}
  ${text(x, y + 246, s.use, 20, 400, C.faintDark)}`;
  });
  const inner = `
  <rect width="${W}" height="${H}" fill="${C.dark}"/>
  <rect width="${W}" height="${H}" fill="url(#colorGlow)"/>
  ${header(
    '04 · ЦВЕТ',
    'Цвет как движение',
    'Градиент ведёт взгляд слева направо: от электрического синего через циан к фиолетовому.',
    true,
  )}

  ${text(2260, 344, 'ГРАДИЕНТ A · ГОРИЗОНТАЛЬНЫЙ, 0°', 21, 600, C.faintDark, 'letter-spacing="2" text-anchor="end"')}
  ${rect(140, 364, 2120, 118, { fill: 'url(#gMain)', rx: 28 })}
  ${text(140, 520, '0% · #2F7BFF', 22, 400, '#A9B8DC')}
  ${text(1200, 520, '48% · #3EDCFF', 22, 400, '#A9B8DC', 'text-anchor="middle"')}
  ${text(2260, 520, '100% · #9B7BFF', 22, 400, '#A9B8DC', 'text-anchor="end"')}

  ${sw}
  ${text(140, 1180, 'Белый #FFFFFF — текст и перекладина A. Градиент — только для A и крупных акцентов, не для фона под текстом.', 24, 400, C.mutedDark)}
  ${footer(5, 8, true)}`;
  return wrap(inner, defs);
}

/* ------------------------------------------------------------------ */
/* 06 · Typography                                                     */
/* ------------------------------------------------------------------ */

function pageType() {
  const cardLeft = 140;
  const cardRight = 1220;
  const cardY = 350;
  const cardW = 1040;
  const cardH = 480;

  const wordmarkSample = `<text x="586" y="758" font-family="${LOGO_FONT}" font-size="46" font-weight="700" fill="${C.ink}">M<tspan fill="${C.brand}">A</tspan><tspan font-weight="400" dx="12">Proxy</tspan></text>`;
  const displaySample = `<text x="140" y="1020" font-family="${LOGO_FONT}" font-size="62" font-weight="700" fill="${C.ink}">M<tspan fill="${C.brand}">A</tspan><tspan font-weight="400" dx="18">Proxy</tspan></text>`;

  const inner = `
  ${lightBg()}
  ${header(
    '05 · ТИПОГРАФИКА',
    'Шрифт как ритм',
    'Bahnschrift держит характер знака. Segoe UI отвечает за ясность текста и интерфейса.',
    false,
  )}

  ${rect(cardLeft, cardY, cardW, cardH, { fill: C.white, rx: 32, stroke: '#DEE6F4', sw: 2 })}
  ${text(188, 408, 'ЛОГОТИП И АКЦЕНТЫ', 21, 600, C.mutedLight, 'letter-spacing="2"')}
  ${text(174, 650, 'Aa', 200, 700, C.ink, '', LOGO_FONT)}
  ${line(544, 430, 544, 790, '#E4EAF6', 2)}
  ${text(586, 492, 'Bahnschrift', 46, 700, C.ink, '', LOGO_FONT)}
  ${text(586, 536, 'Bold / Regular', 26, 600, C.brand)}
  ${text(586, 594, 'Логотип, латинские акценты, цифры.', 25, 400, C.mutedLight)}
  ${wordmarkSample}

  ${rect(cardRight, cardY, cardW, cardH, { fill: C.white, rx: 32, stroke: '#DEE6F4', sw: 2 })}
  ${text(1268, 408, 'ТЕКСТ И ИНТЕРФЕЙС', 21, 600, C.mutedLight, 'letter-spacing="2"')}
  ${text(1254, 650, 'Aa', 200, 700, C.ink)}
  ${line(1624, 430, 1624, 790, '#E4EAF6', 2)}
  ${text(1664, 492, 'Segoe UI', 46, 700, C.ink)}
  ${text(1664, 536, 'Regular / Semibold / Bold', 26, 600, C.brand)}
  ${text(1664, 594, 'Подписи, описания, интерфейс.', 25, 400, C.mutedLight)}
  ${text(1664, 758, 'Простой клиент для Windows', 29, 400, C.ink)}

  ${text(140, 908, 'ИЕРАРХИЯ', 21, 600, C.mutedLight, 'letter-spacing="2.5"')}
  ${line(140, 932, 646, 932, C.lineLight, 2)}
  ${line(678, 932, 1184, 932, C.lineLight, 2)}
  ${line(1216, 932, 1722, 932, C.lineLight, 2)}
  ${line(1754, 932, 2260, 932, C.lineLight, 2)}

  ${displaySample}
  ${text(140, 1072, 'Display · Bahnschrift Bold', 22, 400, C.mutedLight)}
  ${text(140, 1108, '64 / 72 px', 21, 400, C.faintDark)}

  ${text(678, 1020, 'Простой клиент', 46, 600, C.ink)}
  ${text(678, 1072, 'H1 · Segoe UI Semibold', 22, 400, C.mutedLight)}
  ${text(678, 1108, '40 / 48 px', 21, 400, C.faintDark)}

  ${text(1216, 1020, 'Текст для описаний', 30, 400, C.ink)}
  ${text(1216, 1072, 'Body · Segoe UI Regular', 22, 400, C.mutedLight)}
  ${text(1216, 1108, '20 / 30 px', 21, 400, C.faintDark)}

  ${text(1754, 1020, 'MAX ANONIM PROXY', 21, 600, C.ink, 'letter-spacing="3"')}
  ${text(1754, 1072, 'Caption · uppercase', 22, 400, C.mutedLight)}
  ${text(1754, 1108, '14 / 20 px', 21, 400, C.faintDark)}

  ${text(140, 1184, 'Не более двух шрифтов в одном макете. Акцент — цветом, а не дополнительными начертаниями.', 24, 400, C.mutedLight)}
  ${footer(6, 8, false)}`;
  return wrap(inner);
}

/* ------------------------------------------------------------------ */
/* 07 · Rules                                                          */
/* ------------------------------------------------------------------ */

function dontCard(x, y, title, desc, visual, badge = true) {
  const cx = x + 316;
  const cy = y + 152;
  const bx = x + 632 - 58;
  const by = y + 58;
  const badgeMarkup = badge
    ? `<circle cx="${bx}" cy="${by}" r="27" fill="${C.red}"/>
  <path d="M ${bx - 9} ${by - 9} L ${bx + 9} ${by + 9} M ${bx + 9} ${by - 9} L ${bx - 9} ${by + 9}" stroke="#FFFFFF" stroke-width="5" stroke-linecap="round"/>`
    : '';
  return `
  ${rect(x, y, 632, 420, { fill: C.white, rx: 32, stroke: '#DEE6F4', sw: 2 })}
  ${visual}
  ${text(x + 32, y + 326, title, 27, 700, C.ink)}
  ${text(x + 32, y + 364, desc, 21, 400, C.mutedLight)}
  ${badgeMarkup}`;
}

function pageRules() {
  const icon = (file, x, y, size) => img(file, x, y, size, size);
  const card1 = dontCard(
    960,
    350,
    'Не меняйте градиент',
    'Только #2F7BFF → #3EDCFF → #9B7BFF.',
    icon('bad-flat.png', 960 + 201, 350 + 37, 230),
  );
  const card2Visual = fit('bad-stretch.png', 1628 + 316, 350 + 152, 300, 232);
  const card2 = dontCard(
    1628,
    350,
    'Не искажайте и не поворачивайте',
    'Пропорции и угол — только 0°.',
    card2Visual,
  );
  const card3 = dontCard(
    960,
    800,
    'Не меняйте цвет плитки',
    'Только тёмная гамма знака.',
    icon('bad-tile.png', 960 + 201, 800 + 37, 230),
  );
  const outSize = 225;
  const outX = 1628 + (632 - outSize) / 2;
  const outY = 800 + 38;
  const outlineVisual = `
  ${rect(outX + 10, outY + 14, outSize, outSize, { fill: '#000000', rx: 50, opacity: 0.24 })}
  ${img('icon-512.png', outX, outY, outSize, outSize)}
  ${rect(outX, outY, outSize, outSize, { fill: 'none', rx: 50, stroke: C.yellow, sw: 9 })}`;
  const card4 = dontCard(
    1628,
    800,
    'Не добавляйте обводку и тень',
    'Знак не нуждается в эффектах.',
    outlineVisual,
  );

  const bullets = [
    'Официальные SVG и PNG из пакета',
    'Тёмный #070C22 или светлый #F4F7FF фон',
    'Охранное поле и минимальные размеры',
    'В мелких местах — только иконка',
  ];
  let list = '';
  bullets.forEach((b, i) => {
    const y = 864 + i * 52;
    list += `
  <circle cx="193" cy="${y - 8}" r="5" fill="${C.cyan}"/>
  ${text(226, y, b, 25.5, 400, '#C9D6F2')}`;
  });

  const inner = `
  ${lightBg()}
  ${header(
    '06 · ПРАВИЛА',
    'Что можно и нельзя',
    'Знак остаётся собой: тот же градиент, белая перекладина, тёмная плитка и пропорции.',
    false,
  )}

  ${rect(140, 350, 760, 870, { fill: C.dark, rx: 44 })}
  <circle cx="206" cy="400" r="22" fill="${C.cyan}"/>
  <path d="M 196 400 L 204 408 L 217 392" fill="none" stroke="${C.dark}" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>
  ${text(244, 412, 'Так — можно', 34, 700, '#FFFFFF')}
  ${img('icon-512.png', 370, 482, 300, 300)}
  ${list}
  ${text(190, 1112, 'Знак не боится пустоты: дайте ему воздух.', 23, 400, C.faintDark)}
  ${text(190, 1152, 'Проверяйте контраст на тёмном и светлом фоне.', 23, 400, C.faintDark)}

  ${card1}
  ${card2}
  ${card3}
  ${card4}
  ${footer(7, 8, false)}`;
  return wrap(inner);
}

/* ------------------------------------------------------------------ */
/* 08 · Applications                                                   */
/* ------------------------------------------------------------------ */

function pageApps() {
  const defs = `
    <radialGradient id="appsGlow" cx="0.82" cy="0.2" r="0.55">
      <stop offset="0" stop-color="#2F7BFF" stop-opacity="0.26"/>
      <stop offset="0.55" stop-color="#2F7BFF" stop-opacity="0.06"/>
      <stop offset="1" stop-color="#2F7BFF" stop-opacity="0"/>
    </radialGradient>`;

  const sizeRow = [128, 64, 48, 32, 24, 16];
  let ladder = '';
  let sx = 190;
  for (const s of sizeRow) {
    ladder += `${img(`icon-${s}.png`, sx, 1005 - s / 2, s, s)}
  ${text(sx + s / 2, 1116, String(s), 21, 400, C.mutedDark, 'text-anchor="middle"')}
`;
    sx += s + 44;
  }

  const inner = `
  <rect width="${W}" height="${H}" fill="${C.dark}"/>
  <rect width="${W}" height="${H}" fill="url(#appsGlow)"/>
  ${header(
    '07 · ПРИМЕНЕНИЕ',
    'В работе',
    'От иконки 16 px в трее до крупного логотипа в шапке приложения.',
    true,
  )}

  ${rect(140, 350, 1040, 430, { fill: C.light, rx: 36, stroke: '#DEE6F4', sw: 2 })}
  ${text(180, 402, 'СВЕТЛАЯ ТЕМА', 21, 600, C.mutedLight, 'letter-spacing="2"')}
  ${img('lockup-light.png', 335, 453, 650, 223.4)}
  ${text(660, 735, 'Шапка приложения · светлая тема', 22, 400, C.mutedLight, 'text-anchor="middle"')}

  ${rect(1220, 350, 1040, 430, { fill: C.panelDeep, rx: 36, stroke: '#FFFFFF14', sw: 2 })}
  ${text(1260, 402, 'ТЁМНАЯ ТЕМА', 21, 600, C.mutedDark, 'letter-spacing="2"')}
  ${img('lockup-dark-transparent.png', 1415, 453, 650, 223.4)}
  ${text(1740, 735, 'Шапка приложения · тёмная тема', 22, 400, C.mutedDark, 'text-anchor="middle"')}

  ${rect(140, 820, 2120, 420, { fill: C.panel, rx: 36, stroke: '#FFFFFF14', sw: 2 })}
  ${text(190, 886, 'Иконка приложения', 32, 700, '#F5F8FF')}
  ${text(540, 886, '16–256 px · PNG / ICO', 24, 400, C.mutedDark)}
  ${ladder}
  ${text(190, 1172, 'В установщике и крупных карточках — 256 px.', 22, 400, C.mutedDark)}

  ${rect(1230, 940, 940, 92, { fill: '#161A2B', rx: 24, stroke: '#FFFFFF14', sw: 2 })}
  ${img('icon-32.png', 1264, 970, 32, 32)}
  ${text(1314, 999, 'MA Proxy', 28, 600, '#FFFFFF')}
  ${text(2140, 997, 'трей · 16–32 px', 20, 400, C.mutedDark, 'text-anchor="end"')}
  ${text(1230, 1078, 'Панель задач / трей', 22, 400, C.mutedDark)}
  ${text(1230, 1172, 'Иконка читается от 16 px: A сохраняет силуэт.', 22, 400, C.mutedDark)}

  ${footer(8, 8, true)}`;
  return wrap(inner, defs);
}

module.exports = [
  pageCover,
  pageIdea,
  pageLogo,
  pageSpace,
  pageColor,
  pageType,
  pageRules,
  pageApps,
];
