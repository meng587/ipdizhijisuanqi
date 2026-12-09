# IP子网计算器 (IPSubnetCalculator)

一套代码设计、双端实现的网络工具箱应用，包含 **15 个网络功能** 和内置 **IP 子网计算器**，界面与交互双端保持一致。

- **鸿蒙版**：ArkTS + ArkUI（HarmonyOS，支持手机和平板）
- **安卓版**：Kotlin + Jetpack Compose（Android 8.0+）

## 下载安装

从 [Releases](https://github.com/meng587/ipdizhijisuanqi/releases) 下载最新版本：

| 文件 | 平台 | 说明 |
|---|---|---|
| `*-harmonyOS.hap` | 鸿蒙 | 已签名，可直接安装 |
| `*-android.apk` | 安卓 | Android 8.0+（minSdk 26） |

镜像地址：[Gitee](https://gitee.com/meng587/ipdizhijisuanqi) · [AtomGit](https://atomgit.com/ZhangMC666/ipdizhijisuanqi)

## 功能列表

| 功能 | 说明 |
|---|---|
| IP 计算器（主页） | IPv4/IPv6 子网计算，网络地址/广播地址/可用主机数等 |
| 进制转换 | 二进制/八进制/十进制/十六进制互转 |
| 子网划分 | 按子网掩码或主机数划分 IPv4/IPv6 子网 |
| 域名解析 | A/AAAA/CNAME/MX/TXT/NS 等记录查询 |
| 端口扫描 | TCP 端口批量扫描 |
| Telnet | 远程登录测试 |
| Ping | ICMP/TCP Ping，延迟统计 |
| Wake-on-LAN | 局域网唤醒，支持设备管理 |
| IP 查询 | IP 归属地/ASN 查询，IP 质量解读、风险评分、STUN 探测、DNS 泄露检测 |
| 局域网扫描 | 网段设备发现 |
| MAC 查询 | OUI 厂商查询 |
| Whois | 域名/IP 注册信息查询 |
| UDP 测试 | UDP 报文收发测试 |
| HTTP 测试 | HTTP 请求测试，响应头/耗时/状态码 |
| 数值转换 | 常用单位换算 |
| 证书查询 | HTTPS 证书信息与有效期检查 |

## 目录结构

```
├── entry/                  # 鸿蒙版（ArkTS + ArkUI）
│   └── src/main/ets/
│       ├── model/          # 业务模型层（纯逻辑，无 UI 依赖）
│       ├── panels/         # 功能面板
│       ├── components/     # 共享 UI 组件
│       └── pages/          # 页面入口
├── android/                # 安卓版（Kotlin + Jetpack Compose）
│   ├── PORTING.md          # 安卓移植规范文档
│   └── app/src/main/java/com/zmc/ipsubnetcalculator/
│       ├── model/          # 与鸿蒙版 1:1 对应的业务模型层
│       ├── ui/screens/     # 功能面板（与鸿蒙版 panels 对应）
│       ├── ui/components/  # 共享 UI 组件
│       └── ui/home/        # 主页（IP 计算器）
└── AppScope/               # 鸿蒙应用级配置
```

## 构建

### 鸿蒙版

使用 DevEco Studio 打开工程直接构建，或：

```bash
devecocli build
```

### 安卓版

```bash
cd android
./gradlew assembleDebug
# 产物：app/build/outputs/apk/debug/app-debug.apk
```

要求：JDK 17+、Android SDK 35（AGP 8.7.3 / Kotlin 2.0.21 / Compose BOM 2024.12.01）。

## 双端架构说明

双端共享同一套业务模型设计：`model/` 层为纯逻辑代码，与 UI 完全解耦，函数签名、数据结构、错误处理双端一一对应；UI 层各自使用平台声明式框架（ArkUI / Compose）实现相同的界面结构、配色与交互。

安卓版的移植规范、模型对应关系与已知差异见 [android/PORTING.md](android/PORTING.md)。

## License

[MIT](LICENSE)
