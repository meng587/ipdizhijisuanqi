export function parseNumberInBase(text: string, base: number): bigint | null {
  const trimmed: string = text.trim().toLowerCase();
  if (trimmed.length === 0) {
    return null;
  }
  const digitSet: string = '0123456789abcdefghijklmnopqrstuvwxyz'.substring(0, base);
  for (let i = 0; i < trimmed.length; i++) {
    if (digitSet.indexOf(trimmed.charAt(i)) < 0) {
      return null;
    }
  }
  if (base === 10) {
    let start: number = 0;
    while (start < trimmed.length - 1 && trimmed.charAt(start) === '0') {
      start++;
    }
    try {
      return BigInt(trimmed.substring(start));
    } catch (error) {
      return null;
    }
  }
  if (base === 32 || base === 36) {
    let result: bigint = 0n;
    const baseBig: bigint = BigInt(base);
    for (let i = 0; i < trimmed.length; i++) {
      result = result * baseBig + BigInt(digitSet.indexOf(trimmed.charAt(i)));
    }
    return result;
  }
  let prefix: string = '';
  if (base === 2) {
    prefix = '0b';
  } else if (base === 8) {
    prefix = '0o';
  } else if (base === 16) {
    prefix = '0x';
  }
  try {
    return BigInt(prefix + trimmed);
  } catch (error) {
    return null;
  }
}
