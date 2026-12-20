const fs = require('fs');
const path = require('path');
const sharp = require('sharp');

const LOGOS = path.resolve(__dirname, '../../logos/variant-3-flow');
const ASSETS = path.resolve(__dirname, '../assets');
fs.mkdirSync(ASSETS, { recursive: true });

async function main() {
  const iconSvgBuf = fs.readFileSync(path.join(LOGOS, 'icon.svg'));
  const iconSvg = iconSvgBuf.toString('utf8');

  // Transparent dark lockup (the delivered dark lockup has a baked #070C22 background).
  let darkSvg = fs.readFileSync(path.join(LOGOS, 'lockup-dark.svg'), 'utf8');
  darkSvg = darkSvg.replace(/<rect width="1280" height="440" fill="#070C22"\/>\s*/g, '');
  fs.writeFileSync(path.join(ASSETS, 'lockup-dark-transparent.svg'), darkSvg);
  await sharp(Buffer.from(darkSvg)).png().toFile(path.join(ASSETS, 'lockup-dark-transparent.png'));
  fs.copyFileSync(path.join(LOGOS, 'lockup-light.png'), path.join(ASSETS, 'lockup-light.png'));

  // Icon renderings.
  for (const size of [512, 256, 128, 64, 48, 32, 24, 16]) {
    await sharp(iconSvgBuf, { density: 72 }).resize(size, size, { kernel: 'lanczos3' }).png().toFile(path.join(ASSETS, `icon-${size}.png`));
  }

  // Trimmed lockups for measuring clear space and minimum sizes.
  for (const [src, dst] of [
    [path.join(LOGOS, 'lockup-light.png'), 'lockup-light-trim.png'],
    [path.join(ASSETS, 'lockup-dark-transparent.png'), 'lockup-dark-trim.png'],
  ]) {
    const result = await sharp(src).trim().png().toBuffer({ resolveWithObject: true });
    fs.writeFileSync(path.join(ASSETS, dst), result.data);
    console.log(dst, result.info.width + 'x' + result.info.height, 'trimOffsetLeft=' + result.info.trimOffsetLeft, 'trimOffsetTop=' + result.info.trimOffsetTop);
  }

  // Broken examples for the rules page.
  const flatSvg = iconSvg.replace('stroke="url(#v3-a)"', 'stroke="#2F7BFF"');
  fs.writeFileSync(path.join(ASSETS, 'bad-flat.svg'), flatSvg);
  await sharp(Buffer.from(flatSvg), { density: 72 }).resize(512, 512, { kernel: 'lanczos3' }).png().toFile(path.join(ASSETS, 'bad-flat.png'));

  let orangeSvg = iconSvg
    .replace('fill="url(#v3-tile)"', 'fill="#FF7A1A"')
    .replace('fill="url(#v3-glow)"', 'fill="#FFB347" fill-opacity="0.25"');
  fs.writeFileSync(path.join(ASSETS, 'bad-tile.svg'), orangeSvg);
  await sharp(Buffer.from(orangeSvg), { density: 72 }).resize(512, 512, { kernel: 'lanczos3' }).png().toFile(path.join(ASSETS, 'bad-tile.png'));

  const stretched = await sharp(path.join(LOGOS, 'icon-1024.png'))
    .resize(560, 400, { fit: 'fill' })
    .rotate(12, { background: { r: 0, g: 0, b: 0, alpha: 0 } })
    .png()
    .toBuffer();
  fs.writeFileSync(path.join(ASSETS, 'bad-stretch.png'), stretched);

  const meta = {};
  for (const file of fs.readdirSync(ASSETS).filter((f) => f.endsWith('.png'))) {
    const m = await sharp(path.join(ASSETS, file)).metadata();
    meta[file] = { width: m.width, height: m.height };
  }
  fs.writeFileSync(path.join(ASSETS, 'meta.json'), JSON.stringify(meta, null, 2));
  console.log('prepared assets:', Object.keys(meta).length);
}

main().catch((e) => { console.error(e); process.exit(1); });
