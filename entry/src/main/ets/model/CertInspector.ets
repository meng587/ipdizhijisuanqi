import { socket } from '@kit.NetworkKit';
import { cert } from '@kit.DeviceCertificateKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const CERT_CONNECT_TIMEOUT_MS: number = 10000;

export class CertificateSummary {
  readonly subject: string;
  readonly issuer: string;
  readonly versionText: string;
  readonly serialHex: string;
  readonly signatureAlg: string;
  readonly publicKeyAlg: string;
  readonly notBeforeText: string;
  readonly notAfterText: string;
  readonly validityText: string;
  readonly subjectAltNames: string;
  readonly sha256Fingerprint: string;
  readonly sha1Fingerprint: string;
  readonly derLength: number;

  constructor(subject: string, issuer: string, versionText: string, serialHex: string,
    signatureAlg: string, publicKeyAlg: string, notBeforeText: string, notAfterText: string,
    validityText: string, subjectAltNames: string, sha256Fingerprint: string,
    sha1Fingerprint: string, derLength: number) {
    this.subject = subject;
    this.issuer = issuer;
    this.versionText = versionText;
    this.serialHex = serialHex;
    this.signatureAlg = signatureAlg;
    this.publicKeyAlg = publicKeyAlg;
    this.notBeforeText = notBeforeText;
    this.notAfterText = notAfterText;
    this.validityText = validityText;
    this.subjectAltNames = subjectAltNames;
    this.sha256Fingerprint = sha256Fingerprint;
    this.sha1Fingerprint = sha1Fingerprint;
    this.derLength = derLength;
  }
}

function stripTrailingNul(raw: string): string {
  let end: number = raw.length;
  while (end > 0 && raw.charCodeAt(end - 1) === 0) {
    end--;
  }
  return raw.substring(0, end);
}

function pad2(value: number): string {
  return value < 10 ? `0${value}` : value.toString();
}

function parseAsn1Time(raw: string): Date | null {
  const trimmed: string = stripTrailingNul(raw).trim();
  if (trimmed.length === 0) {
    return null;
  }
  const rawMatch: RegExpExecArray | null = /^(\d{12,14})Z$/.exec(trimmed);
  if (rawMatch !== null) {
    const digits: string = rawMatch[1];
    let year: number = parseInt(digits.substring(0, digits.length === 12 ? 2 : 4), 10);
    if (digits.length === 12) {
      year += year < 50 ? 2000 : 1900;
    }
    const offset: number = digits.length === 12 ? 2 : 4;
    const month: number = parseInt(digits.substring(offset, offset + 2), 10) - 1;
    const day: number = parseInt(digits.substring(offset + 2, offset + 4), 10);
    const hour: number = parseInt(digits.substring(offset + 4, offset + 6), 10);
    const minute: number = parseInt(digits.substring(offset + 6, offset + 8), 10);
    const second: number = digits.length >= offset + 10 ? parseInt(digits.substring(offset + 8, offset + 10), 10) : 0;
    const date: Date = new Date(Date.UTC(year, month, day, hour, minute, second));
    if (!isNaN(date.getTime())) {
      return date;
    }
    return null;
  }
  const parsed: number = Date.parse(trimmed);
  if (!isNaN(parsed)) {
    return new Date(parsed);
  }
  return null;
}

function formatCertDate(date: Date): string {
  return `${date.getFullYear()}-${pad2(date.getMonth() + 1)}-${pad2(date.getDate())} ` +
    `${pad2(date.getHours())}:${pad2(date.getMinutes())}`;
}

function buildValidityText(notBefore: Date | null, notAfter: Date | null): string {
  if (notBefore === null || notAfter === null) {
    return '—';
  }
  const now: Date = new Date();
  const nowMs: number = now.getTime();
  if (nowMs < notBefore.getTime()) {
    const days: number = Math.ceil((notBefore.getTime() - nowMs) / 86400000);
    return `尚未生效（${days} 天后生效）`;
  }
  if (nowMs > notAfter.getTime()) {
    const days: number = Math.floor((nowMs - notAfter.getTime()) / 86400000);
    return `已过期（过期 ${days} 天）`;
  }
  const days: number = Math.floor((notAfter.getTime() - nowMs) / 86400000);
  if (days >= 365) {
    const years: number = Math.floor(days / 365);
    return `剩余 ${days} 天（约 ${years} 年）`;
  }
  return `剩余 ${days} 天`;
}

function hexWithColons(bytes: Uint8Array): string {
  let result: string = '';
  for (let i: number = 0; i < bytes.length; i++) {
    if (i > 0) {
      result += ':';
    }
    const hex: string = bytes[i].toString(16).toUpperCase();
    result += hex.length < 2 ? `0${hex}` : hex;
  }
  return result;
}

async function shaFingerprint(bytes: Uint8Array, algName: string): Promise<string> {
  const md: cryptoFramework.Md = cryptoFramework.createMd(algName);
  const input: cryptoFramework.DataBlob = { data: bytes };
  await md.update(input);
  const output: cryptoFramework.DataBlob = await md.digest();
  return hexWithColons(output.data);
}

export class CertInspector {
  private current: socket.TLSSocket | null = null;
  private decoder: util.TextDecoder = util.TextDecoder.create('utf-8');

  cancel(): void {
    const tls: socket.TLSSocket | null = this.current;
    this.current = null;
    if (tls !== null) {
      tls.off('message');
      tls.off('connect');
      tls.off('close');
      tls.off('error');
      tls.close().catch((): void => {
      });
    }
  }

  private closeQuietly(tls: socket.TLSSocket): void {
    if (this.current === tls) {
      this.current = null;
    }
    tls.off('message');
    tls.off('connect');
    tls.off('close');
    tls.off('error');
    tls.close().catch((): void => {
    });
  }

  async inspect(host: string, port: number): Promise<CertificateSummary> {
    this.cancel();
    const tls: socket.TLSSocket = socket.constructTLSSocketInstance();
    this.current = tls;
    tls.on('error', (): void => {
    });
    try {
      const bindAddress: socket.NetAddress = { address: '0.0.0.0', port: 0 };
      await tls.bind(bindAddress);
      const secureOptions: socket.TLSSecureOptions = {
        protocols: [socket.Protocol.TLSv12, socket.Protocol.TLSv13]
      };
      const connectOptions: socket.TLSConnectOptions = {
        address: { address: host, port: port },
        secureOptions: secureOptions,
        skipRemoteValidation: true,
        timeout: CERT_CONNECT_TIMEOUT_MS
      };
      await tls.connect(connectOptions);
      const rawCert: cert.EncodingBlob = await tls.getRemoteCertificate();
      const certLen: number = rawCert.data === undefined ? -1 : rawCert.data.byteLength;
      if (certLen <= 0) {
        throw new Error(`未获取到证书数据（len=${certLen}）`);
      }
      const encodingBlob: cert.EncodingBlob = {
        data: rawCert.data,
        encodingFormat: rawCert.encodingFormat === undefined ? cert.EncodingFormat.FORMAT_DER : rawCert.encodingFormat
      };
      const x509: cert.X509Cert = await cert.createX509Cert(encodingBlob);

      const subjectBlob: cert.DataBlob = x509.getSubjectName(cert.EncodingType.ENCODING_UTF8);
      const subject: string = stripTrailingNul(this.decoder.decodeWithStream(subjectBlob.data));
      const issuer: string = stripTrailingNul(x509.getIssuerName(cert.EncodingType.ENCODING_UTF8));
      const serial: bigint = x509.getCertSerialNumber();
      const serialHex: string = serial.toString(16).toUpperCase();
      const notBefore: Date | null = parseAsn1Time(x509.getNotBeforeTime());
      const notAfter: Date | null = parseAsn1Time(x509.getNotAfterTime());
      let subjectAltNames: string = '';
      try {
        const sanArray: cert.DataArray = x509.getSubjectAltNames();
        const parts: string[] = [];
        for (let i: number = 0; i < sanArray.data.length; i++) {
          const decoded: string = stripTrailingNul(this.decoder.decodeWithStream(sanArray.data[i])).trim();
          if (decoded.length > 0 && parts.indexOf(decoded) < 0) {
            parts.push(decoded);
          }
        }
        subjectAltNames = parts.join(', ');
      } catch (error) {
        subjectAltNames = '';
      }
      let publicKeyAlg: string = '';
      try {
        const publicKey: cryptoFramework.PubKey = x509.getPublicKey();
        const algNameRaw: string = publicKey.algName;
        if (algNameRaw !== undefined && algNameRaw !== null && algNameRaw.length > 0) {
          publicKeyAlg = algNameRaw;
        }
      } catch (error) {
        publicKeyAlg = '';
      }
      const sha256: string = await shaFingerprint(rawCert.data, 'SHA256');
      const sha1: string = await shaFingerprint(rawCert.data, 'SHA1');
      let versionText: string = '—';
      try {
        const versionNum: number = x509.getVersion();
        versionText = `v${versionNum}`;
      } catch (error) {
      }
      let signatureAlg: string = '—';
      try {
        const sigName: string = x509.getSignatureAlgName();
        signatureAlg = sigName;
      } catch (error) {
      }
      const summary: CertificateSummary = new CertificateSummary(
        subject.length > 0 ? subject : '—',
        issuer.length > 0 ? issuer : '—',
        versionText,
        serialHex.length > 0 ? serialHex : '—',
        signatureAlg,
        publicKeyAlg.length > 0 ? publicKeyAlg : '—',
        notBefore !== null ? formatCertDate(notBefore) : '—',
        notAfter !== null ? formatCertDate(notAfter) : '—',
        buildValidityText(notBefore, notAfter),
        subjectAltNames.length > 0 ? subjectAltNames : '—',
        sha256,
        sha1,
        rawCert.data.byteLength
      );
      this.closeQuietly(tls);
      return summary;
    } catch (error) {
      this.closeQuietly(tls);
      let msgText: string = 'no-message';
      let codeNum: number = -1;
      if (error !== undefined && error !== null) {
        const err: BusinessError = error as BusinessError;
        if (err.message !== undefined) {
          msgText = err.message;
        }
        if (err.code !== undefined) {
          codeNum = err.code;
        }
      }
      hilog.error(0x0000, 'CertInspect', 'inspect failed code=%{public}d msg=%{public}s', codeNum, msgText);
      if (msgText.indexOf('timed out') >= 0 || msgText.indexOf('timeout') >= 0) {
        throw new Error('连接超时，请检查主机地址与端口');
      }
      if (msgText.indexOf('Connection refused') >= 0) {
        throw new Error('连接被拒绝，目标端口未开放 TLS 服务');
      }
      if (codeNum === 2303501) {
        throw new Error('TLS 握手失败（2303501），目标可能非 TLS 服务或协议不兼容');
      }
      throw new Error(`[${codeNum}] ${msgText}`);
    }
  }
}
