// 本文件由 spec/model-vectors/gen-ets-vectors.mjs 根据 spec/model-vectors/vectors.json 自动生成，请勿手改。
// 修改向量后重新运行：node spec/model-vectors/gen-ets-vectors.mjs

export interface V4ParseCase {
  input: string;
  bytes: number[] | null;
}
export interface V4MaskToPrefixCase {
  input: string;
  prefix: number;
}
export interface V4PrefixToMaskCase {
  prefix: number;
  mask: string;
}
export interface V4BinaryCase {
  input: string;
  text: string;
}
export interface V4CategoryCase {
  first: number;
  text: string;
}
export interface V4UsageCase {
  ip: string;
  text: string;
}
export interface V6ValidCase {
  input: string;
  full: string;
  compressed: string;
  type: string;
}
export interface V6PrefixCase {
  input: string;
  prefix: number;
}
export interface VectorSubnet {
  cidr: string;
  mask: string;
  range: string;
  broadcast: string;
  usable: number;
  hostsNeeded: number;
}
export interface FLSMCase {
  net: string;
  origMask: string;
  newPrefix: number;
  summary: string;
  subnets: VectorSubnet[];
}
export interface FLSMErrorCase {
  net: string;
  origMask: string;
  newPrefix: number;
  error: string;
}
export interface VLSMCase {
  net: string;
  origMask: string;
  hosts: string;
  summary: string;
  subnets: VectorSubnet[];
}
export interface VLSMErrorCase {
  net: string;
  origMask: string;
  hosts: string;
  error: string;
}
export interface SanTextPairCase {
  fn: string;
  input: string;
  output: string;
}
export interface ValidateCase {
  fn: string;
  text: string;
  max: number;
  error: string;
}
export interface MacBytesCase {
  text: string;
  bytes: number[];
}
export interface BaseParseCase {
  text: string;
  base: number;
  value: string | null;
}

export const V4_PARSE: V4ParseCase[] = [
  {"input":"192.168.1.10","bytes":[192,168,1,10]},
  {"input":"0.0.0.0","bytes":[0,0,0,0]},
  {"input":"255.255.255.255","bytes":[255,255,255,255]},
  {"input":" 10.0.0.1 ","bytes":[10,0,0,1]},
  {"input":"010.1.1.1","bytes":[10,1,1,1]},
  {"input":"","bytes":null},
  {"input":"192.168.1","bytes":null},
  {"input":"192.168.1.256","bytes":null},
  {"input":"192.168.1.1.1","bytes":null},
  {"input":"192.168..1","bytes":null},
  {"input":"192.168.1.a","bytes":null},
  {"input":"192.168.1.1000","bytes":null},
  {"input":"-1.0.0.0","bytes":null},
];

export const V4_MASK_TO_PREFIX: V4MaskToPrefixCase[] = [
  {"input":"24","prefix":24},
  {"input":"/24","prefix":24},
  {"input":"/32","prefix":32},
  {"input":"0","prefix":0},
  {"input":"32","prefix":32},
  {"input":"33","prefix":-1},
  {"input":"-1","prefix":-1},
  {"input":"255.255.255.0","prefix":24},
  {"input":"255.255.255.128","prefix":25},
  {"input":"255.255.255.255","prefix":32},
  {"input":"0.0.0.0","prefix":0},
  {"input":"255.255.254.0","prefix":23},
  {"input":"255.0.255.0","prefix":-1},
  {"input":"255.255.255.1","prefix":-1},
  {"input":"abc","prefix":-1},
  {"input":"","prefix":-1},
];

export const V4_PREFIX_TO_MASK: V4PrefixToMaskCase[] = [
  {"prefix":0,"mask":"0.0.0.0"},
  {"prefix":1,"mask":"128.0.0.0"},
  {"prefix":8,"mask":"255.0.0.0"},
  {"prefix":24,"mask":"255.255.255.0"},
  {"prefix":30,"mask":"255.255.255.252"},
  {"prefix":31,"mask":"255.255.255.254"},
  {"prefix":32,"mask":"255.255.255.255"},
];

export const V4_BINARY: V4BinaryCase[] = [
  {"input":"192.168.1.10","text":"11000000.10101000.00000001.00001010"},
  {"input":"0.0.0.0","text":"00000000.00000000.00000000.00000000"},
  {"input":"255.255.255.255","text":"11111111.11111111.11111111.11111111"},
];

export const V4_CATEGORY: V4CategoryCase[] = [
  {"first":0,"text":"保留（本网络）"},
  {"first":10,"text":"A 类"},
  {"first":127,"text":"A 类（环回地址）"},
  {"first":128,"text":"B 类"},
  {"first":191,"text":"B 类"},
  {"first":192,"text":"C 类"},
  {"first":223,"text":"C 类"},
  {"first":224,"text":"D 类（组播）"},
  {"first":239,"text":"D 类（组播）"},
  {"first":240,"text":"E 类（实验保留）"},
  {"first":255,"text":"E 类（实验保留）"},
];

export const V4_USAGE: V4UsageCase[] = [
  {"ip":"0.1.2.3","text":"本网络地址（0.0.0.0/8，RFC 1122）"},
  {"ip":"10.1.2.3","text":"私有地址（RFC 1918）"},
  {"ip":"172.16.0.1","text":"私有地址（RFC 1918）"},
  {"ip":"172.31.255.254","text":"私有地址（RFC 1918）"},
  {"ip":"172.32.0.1","text":"公网地址"},
  {"ip":"192.168.0.1","text":"私有地址（RFC 1918）"},
  {"ip":"127.0.0.1","text":"环回地址（127.0.0.0/8）"},
  {"ip":"169.254.1.1","text":"链路本地地址（Link-Local）"},
  {"ip":"100.64.0.1","text":"运营商级 NAT 地址（RFC 6598）"},
  {"ip":"100.128.0.1","text":"公网地址"},
  {"ip":"224.0.0.1","text":"组播地址（224.0.0.0/4）"},
  {"ip":"239.255.255.250","text":"组播地址（224.0.0.0/4）"},
  {"ip":"240.0.0.1","text":"保留地址（240.0.0.0/4，含受限广播）"},
  {"ip":"255.255.255.255","text":"保留地址（240.0.0.0/4，含受限广播）"},
  {"ip":"8.8.8.8","text":"公网地址"},
];

export const V6_VALID: V6ValidCase[] = [
  {"input":"2001:db8::1","full":"2001:0db8:0000:0000:0000:0000:0000:0001","compressed":"2001:db8::1","type":"文档保留地址 (2001:db8::/32)"},
  {"input":"::","full":"0000:0000:0000:0000:0000:0000:0000:0000","compressed":"::","type":"未指定地址 (::)"},
  {"input":"::1","full":"0000:0000:0000:0000:0000:0000:0000:0001","compressed":"::1","type":"环回地址 (::1)"},
  {"input":"fe80::1","full":"fe80:0000:0000:0000:0000:0000:0000:0001","compressed":"fe80::1","type":"链路本地地址 (fe80::/10)"},
  {"input":"240e:e9a:100::35","full":"240e:0e9a:0100:0000:0000:0000:0000:0035","compressed":"240e:e9a:100::35","type":"全球单播地址 (2000::/3)"},
  {"input":"::ffff:192.168.1.1","full":"0000:0000:0000:0000:0000:ffff:c0a8:0101","compressed":"::ffff:c0a8:101","type":"IPv4 映射地址 (::ffff:0:0/96)"},
  {"input":"64:ff9b::1.2.3.4","full":"0064:ff9b:0000:0000:0000:0000:0102:0304","compressed":"64:ff9b::102:304","type":"NAT64 转换地址 (64:ff9b::/96)"},
  {"input":"2002::1","full":"2002:0000:0000:0000:0000:0000:0000:0001","compressed":"2002::1","type":"6to4 隧道地址 (2002::/16)"},
  {"input":"fc00::1","full":"fc00:0000:0000:0000:0000:0000:0000:0001","compressed":"fc00::1","type":"唯一本地地址 (fc00::/7)"},
  {"input":"ff02::1","full":"ff02:0000:0000:0000:0000:0000:0000:0001","compressed":"ff02::1","type":"组播地址 (ff00::/8)"},
  {"input":"2001:db8:0:1:0:0:0:1","full":"2001:0db8:0000:0001:0000:0000:0000:0001","compressed":"2001:db8:0:1::1","type":"文档保留地址 (2001:db8::/32)"},
  {"input":"1:0:2:0:3:0:4:0","full":"0001:0000:0002:0000:0003:0000:0004:0000","compressed":"1:0:2:0:3:0:4:0","type":"保留地址"},
  {"input":"2001:DB8::","full":"2001:0db8:0000:0000:0000:0000:0000:0000","compressed":"2001:db8::","type":"文档保留地址 (2001:db8::/32)"},
];

export const V6_INVALID: string[] = [
  "",
  "1:2:3:4:5:6:7",
  "1:2:3:4:5:6:7:8:9",
  "1::2::3",
  "gggg::1",
  "12345::1",
  "2001:db8::1::",
  "1:2:3:4:5:6:7:8::",
  "::1.2.3.256",
  "2001:db8:0:0:0:0:0:1::",
  "1.2.3.4",
];

export const V6_PREFIX: V6PrefixCase[] = [
  {"input":"64","prefix":64},
  {"input":"/64","prefix":64},
  {"input":"0","prefix":0},
  {"input":"128","prefix":128},
  {"input":"129","prefix":-1},
  {"input":"-1","prefix":-1},
  {"input":"ab","prefix":-1},
  {"input":"","prefix":-1},
  {"input":"/","prefix":-1},
];

export const SPLIT_FLSM: FLSMCase[] = [
  {"net":"192.168.1.0","origMask":"24","newPrefix":26,"summary":"192.168.1.0/24 等长划分为 4 个子网（每个 /26）","subnets":[{"cidr":"192.168.1.0/26","mask":"255.255.255.192","range":"192.168.1.1 ~ 192.168.1.62","broadcast":"192.168.1.63","usable":62,"hostsNeeded":-1},{"cidr":"192.168.1.64/26","mask":"255.255.255.192","range":"192.168.1.65 ~ 192.168.1.126","broadcast":"192.168.1.127","usable":62,"hostsNeeded":-1},{"cidr":"192.168.1.128/26","mask":"255.255.255.192","range":"192.168.1.129 ~ 192.168.1.190","broadcast":"192.168.1.191","usable":62,"hostsNeeded":-1},{"cidr":"192.168.1.192/26","mask":"255.255.255.192","range":"192.168.1.193 ~ 192.168.1.254","broadcast":"192.168.1.255","usable":62,"hostsNeeded":-1}]},
  {"net":"192.168.1.130","origMask":"255.255.255.0","newPrefix":25,"summary":"192.168.1.0/24 等长划分为 2 个子网（每个 /25）\n输入地址已自动对齐到网络地址","subnets":[{"cidr":"192.168.1.0/25","mask":"255.255.255.128","range":"192.168.1.1 ~ 192.168.1.126","broadcast":"192.168.1.127","usable":126,"hostsNeeded":-1},{"cidr":"192.168.1.128/25","mask":"255.255.255.128","range":"192.168.1.129 ~ 192.168.1.254","broadcast":"192.168.1.255","usable":126,"hostsNeeded":-1}]},
  {"net":"172.16.0.0","origMask":"30","newPrefix":31,"summary":"172.16.0.0/30 等长划分为 2 个子网（每个 /31）","subnets":[{"cidr":"172.16.0.0/31","mask":"255.255.255.254","range":"172.16.0.0 ~ 172.16.0.1","broadcast":"172.16.0.1","usable":2,"hostsNeeded":-1},{"cidr":"172.16.0.2/31","mask":"255.255.255.254","range":"172.16.0.2 ~ 172.16.0.3","broadcast":"172.16.0.3","usable":2,"hostsNeeded":-1}]},
];

export const SPLIT_FLSM_ERRORS: FLSMErrorCase[] = [
  {"net":"192.168.1","origMask":"24","newPrefix":26,"error":"网络地址格式不正确，请输入如 192.168.1.0"},
  {"net":"192.168.1.0","origMask":"abc","newPrefix":26,"error":"原前缀长度不正确，支持 0-32 或点分十进制掩码"},
  {"net":"192.168.1.0","origMask":"24","newPrefix":24,"error":"新前缀长度需大于原前缀 /24 且不超过 32"},
  {"net":"192.168.1.0","origMask":"16","newPrefix":26,"error":"子网数量过多（1024 个），最多支持 512 个，请减小划分粒度"},
];

export const SPLIT_VLSM: VLSMCase[] = [
  {"net":"192.168.1.0","origMask":"24","hosts":"50,20,10,2,1","summary":"192.168.1.0/24 按主机数需求划分为 5 个子网（从大到小依次分配）\n剩余可用空间：192.168.1.115 ~ 192.168.1.254","subnets":[{"cidr":"192.168.1.0/26","mask":"255.255.255.192","range":"192.168.1.1 ~ 192.168.1.62","broadcast":"192.168.1.63","usable":62,"hostsNeeded":50},{"cidr":"192.168.1.64/27","mask":"255.255.255.224","range":"192.168.1.65 ~ 192.168.1.94","broadcast":"192.168.1.95","usable":30,"hostsNeeded":20},{"cidr":"192.168.1.96/28","mask":"255.255.255.240","range":"192.168.1.97 ~ 192.168.1.110","broadcast":"192.168.1.111","usable":14,"hostsNeeded":10},{"cidr":"192.168.1.112/31","mask":"255.255.255.254","range":"192.168.1.112 ~ 192.168.1.113","broadcast":"192.168.1.113","usable":2,"hostsNeeded":2},{"cidr":"192.168.1.114/32","mask":"255.255.255.255","range":"192.168.1.114 ~ 192.168.1.114","broadcast":"192.168.1.114","usable":1,"hostsNeeded":1}]},
  {"net":"10.0.0.0","origMask":"255.255.255.0","hosts":"2 1","summary":"10.0.0.0/24 按主机数需求划分为 2 个子网（从大到小依次分配）\n剩余可用空间：10.0.0.3 ~ 10.0.0.254","subnets":[{"cidr":"10.0.0.0/31","mask":"255.255.255.254","range":"10.0.0.0 ~ 10.0.0.1","broadcast":"10.0.0.1","usable":2,"hostsNeeded":2},{"cidr":"10.0.0.2/32","mask":"255.255.255.255","range":"10.0.0.2 ~ 10.0.0.2","broadcast":"10.0.0.2","usable":1,"hostsNeeded":1}]},
  {"net":"192.168.10.0","origMask":"24","hosts":"60,60,60,60","summary":"192.168.10.0/24 按主机数需求划分为 4 个子网（从大到小依次分配）\n地址空间已全部分配","subnets":[{"cidr":"192.168.10.0/26","mask":"255.255.255.192","range":"192.168.10.1 ~ 192.168.10.62","broadcast":"192.168.10.63","usable":62,"hostsNeeded":60},{"cidr":"192.168.10.64/26","mask":"255.255.255.192","range":"192.168.10.65 ~ 192.168.10.126","broadcast":"192.168.10.127","usable":62,"hostsNeeded":60},{"cidr":"192.168.10.128/26","mask":"255.255.255.192","range":"192.168.10.129 ~ 192.168.10.190","broadcast":"192.168.10.191","usable":62,"hostsNeeded":60},{"cidr":"192.168.10.192/26","mask":"255.255.255.192","range":"192.168.10.193 ~ 192.168.10.254","broadcast":"192.168.10.255","usable":62,"hostsNeeded":60}]},
];

export const SPLIT_VLSM_ERRORS: VLSMErrorCase[] = [
  {"net":"192.168.0.0","origMask":"28","hosts":"10,10","error":"地址空间不足：第 2 组（需 10 台）超出 192.168.0.0/28 范围"},
  {"net":"192.168.1.0","origMask":"24","hosts":"0","error":"主机数格式不正确，请输入 1-16777214 之间的数字，最多 16 组，逗号分隔"},
  {"net":"192.168.1.0","origMask":"24","hosts":"abc","error":"主机数格式不正确，请输入 1-16777214 之间的数字，最多 16 组，逗号分隔"},
  {"net":"192.168.1.0","origMask":"24","hosts":"","error":"主机数格式不正确，请输入 1-16777214 之间的数字，最多 16 组，逗号分隔"},
];

export const SAN_TEXT_PAIRS: SanTextPairCase[] = [
  {"fn":"normalize","input":"１９２．１６８．１．１","output":"192.168.1.1"},
  {"fn":"normalize","input":"ＡＢ：ｃｄ。","output":"AB:cd."},
  {"fn":"sanitizeIpV4","input":"192.168.1.1a","output":"192.168.1.1"},
  {"fn":"sanitizeIpV4","input":" 1 2 . 3 ","output":"12.3"},
  {"fn":"sanitizeIpV6","input":"2001:DB8::1zz","output":"2001:DB8::1"},
  {"fn":"sanitizeIpV6","input":"ＦＥ８０：：１","output":"FE80::1"},
  {"fn":"sanitizeDigits","input":"12a3","output":"123"},
  {"fn":"sanitizeDigits","input":"１２３","output":"123"},
  {"fn":"sanitizeHex","input":"aF-12","output":"aF12"},
  {"fn":"sanitizeDomain","input":"A-b.c1!","output":"A-b.c1"},
];

export const SAN_VALIDATE_CASES: ValidateCase[] = [
  {"fn":"validateIp","text":"192.168.1.1","max":0,"error":""},
  {"fn":"validateIp","text":"192.168.1.","max":0,"error":""},
  {"fn":"validateIp","text":"1a.2","max":0,"error":"每段数值 0-255"},
  {"fn":"validateIp","text":"1.2.3.256","max":0,"error":"每段数值 0-255"},
  {"fn":"validateIp","text":"1.2.3.4.5","max":0,"error":"IP 地址最多 4 段"},
  {"fn":"validateIp","text":"1..3","max":0,"error":"IP 段不能为空"},
  {"fn":"validateIp","text":"-1.2.3.4","max":0,"error":"每段数值 0-255"},
  {"fn":"validateIp","text":"1.2.3.4 ","max":0,"error":""},
  {"fn":"validateCompleteIp","text":"192.168.1.10","max":0,"error":""},
  {"fn":"validateCompleteIp","text":"1a.2.3.4","max":0,"error":"IP 每段需为 0-255 的数字"},
  {"fn":"validateCompleteIp","text":"1.2.3","max":0,"error":"IP 地址需为 4 段，如 192.168.1.10"},
  {"fn":"validateCompleteIp","text":"","max":0,"error":"请输入主机地址"},
  {"fn":"validateCompleteIp","text":"-1.2.3.4","max":0,"error":"IP 每段需为 0-255 的数字"},
  {"fn":"validatePort","text":"","max":0,"error":""},
  {"fn":"validatePort","text":"80","max":0,"error":""},
  {"fn":"validatePort","text":"65535","max":0,"error":""},
  {"fn":"validatePort","text":"0","max":0,"error":"端口范围 1-65535"},
  {"fn":"validatePort","text":"65536","max":0,"error":"端口范围 1-65535"},
  {"fn":"validatePort","text":"12a","max":0,"error":"端口范围 1-65535"},
  {"fn":"validatePort","text":"-1","max":0,"error":"端口范围 1-65535"},
  {"fn":"validateHost","text":"192.168.1","max":0,"error":""},
  {"fn":"validateHost","text":"2001:db8::1","max":0,"error":""},
  {"fn":"validateHost","text":"2001:db8::1:2:3:4:5:6:7:8","max":0,"error":"IPv6 地址段数超限"},
  {"fn":"validateHost","text":"::::","max":0,"error":"IPv6 格式不正确"},
  {"fn":"validateCompleteHost","text":"192.168.1.10","max":0,"error":""},
  {"fn":"validateCompleteHost","text":"2001:db8::1","max":0,"error":""},
  {"fn":"validateCompleteHost","text":"2001::db8::1","max":0,"error":"IPv6 地址格式不正确，如 240e:e9a:100::35"},
  {"fn":"validateCompleteHost","text":"1.2.3","max":0,"error":"IP 地址需为 4 段，如 192.168.1.10"},
  {"fn":"validateCompleteHost","text":"","max":0,"error":"请输入主机地址"},
  {"fn":"validateDomain","text":"www.example.com","max":0,"error":""},
  {"fn":"validateDomain","text":"-abc.com","max":0,"error":"域名每段不能以 - 开头或结尾"},
  {"fn":"validateDomain","text":"a..b","max":0,"error":"域名的每段不能为空"},
  {"fn":"validateCompleteDomain","text":"www.example.com","max":0,"error":""},
  {"fn":"validateCompleteDomain","text":"localhost","max":0,"error":"域名需至少两段，如 www.example.com"},
  {"fn":"validateCompleteDomain","text":"a-.com","max":0,"error":"域名每段不能以 - 开头或结尾"},
  {"fn":"validateMacInput","text":"AABBCCDDEEFF","max":0,"error":""},
  {"fn":"validateMacInput","text":"AABBCCDDEEFF00","max":0,"error":"MAC 地址为 12 位十六进制（6 组）"},
  {"fn":"validateCompleteMac","text":"AA:BB:CC:DD:EE:FF","max":0,"error":""},
  {"fn":"validateCompleteMac","text":"AA-BB-CC-DD-EE-FF","max":0,"error":""},
  {"fn":"validateCompleteMac","text":"AA:BB:CC:DD:EE","max":0,"error":"MAC 地址需为 12 位十六进制，如 AA:BB:CC:DD:EE:FF"},
  {"fn":"validateCompleteMac","text":"GG:BB:CC:DD:EE:FF","max":0,"error":"MAC 地址含非法字符"},
  {"fn":"validateCount","text":"","max":10,"error":""},
  {"fn":"validateCount","text":"10","max":10,"error":""},
  {"fn":"validateCount","text":"0","max":10,"error":"次数范围 1-10"},
  {"fn":"validateCount","text":"11","max":10,"error":"次数范围 1-10"},
  {"fn":"validateCount","text":"x","max":10,"error":"次数范围 1-10"},
  {"fn":"validateCount","text":"-1","max":10,"error":"次数范围 1-10"},
];

export const SAN_MAC_BYTES: MacBytesCase[] = [
  {"text":"AA:BB:CC:DD:EE:FF","bytes":[170,187,204,221,238,255]},
  {"text":"00-00-00-00-00-01","bytes":[0,0,0,0,0,1]},
];

export const BASE_PARSE: BaseParseCase[] = [
  {"text":"ff","base":16,"value":"255"},
  {"text":"1010","base":2,"value":"10"},
  {"text":"777","base":8,"value":"511"},
  {"text":"123","base":10,"value":"123"},
  {"text":"000123","base":10,"value":"123"},
  {"text":"zz","base":36,"value":"1295"},
  {"text":"Z","base":36,"value":"35"},
  {"text":"10","base":32,"value":"32"},
  {"text":"  101 ","base":2,"value":"5"},
  {"text":"7fffffffffffffff","base":16,"value":"9223372036854775807"},
  {"text":"ffffffffffffffff","base":16,"value":"18446744073709551615"},
  {"text":"123456789012345678901234567890","base":10,"value":"123456789012345678901234567890"},
  {"text":"102","base":2,"value":null},
  {"text":"12a","base":10,"value":null},
  {"text":"0x1f","base":16,"value":null},
  {"text":"","base":16,"value":null},
];
