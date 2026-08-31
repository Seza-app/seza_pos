function encodeSvg(svg) {
  return `data:image/svg+xml;charset=utf-8,${encodeURIComponent(svg)}`;
}

function generatePseudoQrDataUrl(text) {
  const size = 21;
  const cell = 8;
  let hash = 0;

  for (let index = 0; index < text.length; index += 1) {
    hash = ((hash << 5) - hash) + text.charCodeAt(index);
    hash |= 0;
  }

  const modules = [];
  for (let y = 0; y < size; y += 1) {
    for (let x = 0; x < size; x += 1) {
      const inFinder =
        (x < 7 && y < 7) ||
        (x >= size - 7 && y < 7) ||
        (x < 7 && y >= size - 7);

      const border =
        (x === 0 || x === 6 || y === 0 || y === 6) && (x < 7 && y < 7) ||
        (x === size - 7 || x === size - 1 || y === 0 || y === 6) && (x >= size - 7 && y < 7) ||
        (x === 0 || x === 6 || y === size - 7 || y === size - 1) && (x < 7 && y >= size - 7);

      const center =
        (x >= 2 && x <= 4 && y >= 2 && y <= 4) ||
        (x >= size - 5 && x <= size - 3 && y >= 2 && y <= 4) ||
        (x >= 2 && x <= 4 && y >= size - 5 && y <= size - 3);

      const filled = inFinder ? border || center : (((x * 17) + (y * 31) + hash) & 1) === 0;
      if (filled) {
        modules.push(`<rect x="${x * cell}" y="${y * cell}" width="${cell}" height="${cell}" rx="1" ry="1"/>`);
      }
    }
  }

  const svg = `
    <svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${size * cell} ${size * cell}" role="img" aria-label="Activation QR code">
      <rect width="100%" height="100%" fill="#ffffff"/>
      <g fill="#0d1b2a">${modules.join('')}</g>
    </svg>
  `.trim();

  return encodeSvg(svg);
}

module.exports = { generatePseudoQrDataUrl };
