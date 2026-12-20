const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const sharp = require('sharp');

const pages = require('./pages');
const { W, H, C } = require('./helpers');

const ROOT = path.resolve(__dirname, '..');
const PAGES_DIR = path.join(ROOT, 'pages');
const SVG_DIR = path.join(__dirname, 'pages-svg');
const PDF_PATH = path.join(ROOT, 'MA-Proxy-Brandbook.pdf');

const PAGE_NAMES = [
  'Обложка',
  'Идея',
  'Логотип',
  'Охранное поле',
  'Цвет',
  'Типографика',
  'Правила',
  'Применение',
];

function pdfString(s) {
  return s.replace(/\\/g, '\\\\').replace(/\(/g, '\\(').replace(/\)/g, '\\)');
}

function writePdf(pagePngBuffers) {
  return (async () => {
    const images = [];
    for (const png of pagePngBuffers) {
      const raw = await sharp(png).removeAlpha().raw().toBuffer();
      if (raw.length !== W * H * 3) {
        throw new Error(`Unexpected RGB buffer size: ${raw.length}`);
      }
      const deflated = zlib.deflateSync(raw, { level: 9 });
      images.push(deflated);
    }
    const n = images.length;
    const total = 3 + 3 * n;
    const objects = new Array(total + 1);
    const kids = [];
    for (let i = 0; i < n; i++) {
      const pageObj = 4 + 3 * i;
      const contentObj = 5 + 3 * i;
      const imageObj = 6 + 3 * i;
      kids.push(`${pageObj} 0 R`);

      objects[pageObj] = {
        head: `<< /Type /Page /Parent 2 0 R /MediaBox [0 0 960 540] /Resources << /XObject << /Im0 ${imageObj} 0 R >> >> /Contents ${contentObj} 0 R >>`,
        data: null,
      };
      const content = Buffer.from(`q 960 0 0 540 0 0 cm /Im0 Do Q\n`, 'ascii');
      objects[contentObj] = {
        head: `<< /Length ${content.length} >>`,
        data: content,
      };
      objects[imageObj] = {
        head: `<< /Type /XObject /Subtype /Image /Width ${W} /Height ${H} /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /Length ${images[i].length} >>`,
        data: images[i],
      };
    }
    objects[1] = { head: `<< /Type /Catalog /Pages 2 0 R >>`, data: null };
    objects[2] = {
      head: `<< /Type /Pages /Kids [${kids.join(' ')}] /Count ${n} >>`,
      data: null,
    };
    objects[3] = {
      head: `<< /Title (${pdfString('MA Proxy - Mini Brand Book - Potok')}) /Author (${pdfString(
        'MA Proxy',
      )}) /Subject (${pdfString('Mini brand book, Potok direction')}) /Creator (${pdfString(
        'MA Proxy brandbook build',
      )}) /Producer (${pdfString('Node.js + sharp')}) >>`,
      data: null,
    };

    const chunks = [];
    let offset = 0;
    const push = (buf) => {
      const b = Buffer.isBuffer(buf) ? buf : Buffer.from(buf, 'binary');
      chunks.push(b);
      offset += b.length;
    };
    push(Buffer.from('%PDF-1.4\n%\xE2\xE3\xCF\xD3\n', 'binary'));
    const offsets = new Array(total + 1);
    for (let i = 1; i <= total; i++) {
      offsets[i] = offset;
      const obj = objects[i];
      if (!obj) throw new Error(`Missing PDF object ${i}`);
      push(`${i} 0 obj\n${obj.head}\n`);
      if (obj.data !== null) {
        push('stream\n');
        push(obj.data);
        push('\nendstream\n');
      }
      push('endobj\n');
    }
    const xrefOffset = offset;
    push(`xref\n0 ${total + 1}\n`);
    push('0000000000 65535 f \n');
    for (let i = 1; i <= total; i++) {
      push(`${String(offsets[i]).padStart(10, '0')} 00000 n \n`);
    }
    push(
      `trailer\n<< /Size ${total + 1} /Root 1 0 R /Info 3 0 R >>\nstartxref\n${xrefOffset}\n%%EOF\n`,
    );
    fs.writeFileSync(PDF_PATH, Buffer.concat(chunks));
    return { bytes: Buffer.concat(chunks).length, objects: total };
  })();
}

function overviewSvg(pageUris) {
  const thumbW = 540;
  const thumbH = 303.75;
  const gapX = 24;
  const marginX = 84;
  const top = 56;
  const rowGap = 74;
  const H2 = top + 2 * (thumbH + rowGap) - 14;
  const W2 = 2400;
  const labels = [
    '01 · Обложка',
    '02 · Идея',
    '03 · Логотип',
    '04 · Охранное поле',
    '05 · Цвет',
    '06 · Типографика',
    '07 · Правила',
    '08 · Применение',
  ];
  let body = '';
  pageUris.forEach((uri, i) => {
    const col = i % 4;
    const row = Math.floor(i / 4);
    const x = marginX + col * (thumbW + gapX);
    const y = top + row * (thumbH + rowGap);
    body += `<rect x="${x}" y="${y}" width="${thumbW}" height="${thumbH}" fill="#FFFFFF"/>
<image x="${x}" y="${y}" width="${thumbW}" height="${thumbH}" href="${uri}"/>
<rect x="${x}" y="${y}" width="${thumbW}" height="${thumbH}" fill="none" stroke="#C9D4E8" stroke-width="2"/>
<text x="${x + thumbW / 2}" y="${y + thumbH + 34}" text-anchor="middle" font-family="Segoe UI, Arial, sans-serif" font-size="22" fill="#5B6A8A">${labels[i]}</text>`;
  });
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${W2}" height="${H2}" viewBox="0 0 ${W2} ${H2}">
<rect width="${W2}" height="${H2}" fill="#E9EEF8"/>
${body}
</svg>`;
}

async function main() {
  fs.mkdirSync(PAGES_DIR, { recursive: true });
  fs.mkdirSync(SVG_DIR, { recursive: true });
  const pngs = [];
  for (let i = 0; i < pages.length; i++) {
    const svg = pages[i]();
    const name = `page-${String(i + 1).padStart(2, '0')}`;
    fs.writeFileSync(path.join(SVG_DIR, `${name}.svg`), svg);
    const png = await sharp(Buffer.from(svg), { density: 72 }).png().toBuffer();
    const meta = await sharp(png).metadata();
    if (meta.width !== W || meta.height !== H) {
      throw new Error(`${name}: expected ${W}x${H}, got ${meta.width}x${meta.height}`);
    }
    fs.writeFileSync(path.join(PAGES_DIR, `${name}.png`), png);
    pngs.push(png);
    console.log('rendered', name, meta.width + 'x' + meta.height, Math.round(png.length / 1024) + ' KB');
  }

  const pdfInfo = await writePdf(pngs);
  console.log('pdf', PDF_PATH, Math.round(pdfInfo.bytes / 1024) + ' KB', 'objects=' + pdfInfo.objects);

  const pageUris = pngs.map((b) => 'data:image/png;base64,' + b.toString('base64'));
  const ov = overviewSvg(pageUris);
  fs.writeFileSync(path.join(__dirname, 'overview.svg'), ov);
  await sharp(Buffer.from(ov), { density: 72 }).png().toFile(path.join(ROOT, 'overview.png'));
  console.log('overview', path.join(ROOT, 'overview.png'));
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
