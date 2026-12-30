# openwrt-tsubasa

[![Build ipk and release](https://github.com/mirorr404/openwrt-tsubasa/actions/workflows/build.yml/badge.svg)](https://github.com/mirorr404/openwrt-tsubasa/actions/workflows/build.yml)
[![Latest release](https://img.shields.io/github/v/release/mirorr404/openwrt-tsubasa)](https://github.com/mirorr404/openwrt-tsubasa/releases/latest)

OpenWrt / LuCI plugin for [tsubasa](https://github.com/AFK-in-RL/tsubasa),
a UDP tunnel / VPN for bad network paths. Prebuilt packages (x86_64 / aarch64 / all) are on the
[Releases](https://github.com/mirorr404/openwrt-tsubasa/releases) page:
`.ipk` for OpenWrt 24.10 and older (opkg), `.apk` for OpenWrt 25.12+
(apk). GitHub Actions rebuilds them when upstream releases a new version.

给 [tsubasa](https://github.com/AFK-in-RL/tsubasa) 做的 OpenWrt 插件：
一个专为烂线路设计的 UDP 隧道 / VPN，用前向纠错（FEC）重建丢的包、
多条路由并行，适合普通线路 VPS 晚高峰丢包、看 YouTube 卡的情况。

包含两部分：

| 包 | 作用 |
|---|---|
| `luci-app-tsubasa` | LuCI 界面（服务 → Tsubasa）、UCI 配置、procd 服务、局域网 NAT/转发规则、核心下载更新 |
| `tsubasa` | 核心程序 `tsubasa-tun`（官方预编译静态二进制，x86_64 / aarch64） |

当前版本 313.91，与 310/312/313 旧版同代际互通。
313.90 是安全修复（陌生人可让旧版服务端占用大量内存并挡住新客户端），
服务端至少应升到 313.90；313.91 是小更新（服务端端口 443/8443 相关），
建议客户端与服务端一起更新。

> yamabiko 客户端（TCP 流模式 + 国内直连分流）是单独项目
> [openwrt-yamabiko](https://github.com/mirorr404/openwrt-yamabiko)，
> 本插件只含 tsubasa-tun 逐包客户端 + 服务端。两个插件只装一个，
> 避免 TUN / 路由冲突。

> 许可证：tsubasa 是 PolyForm Noncommercial 1.0.0，**仅限非商业使用**；
> 其握手协议未经外部审查。本插件按同一许可证分发。

## 安装

支持两个大版本，包格式不同，不要混用：

| OpenWrt | 包管理器 | 下载 |
|---|---|---|
| 23.05 / 24.10 | opkg | `.ipk` |
| 25.12 及更新（含 snapshot） | apk | `.apk` |

闪存至少留出约 8 MB 给核心。

### OpenWrt 24.10 及更早（ipk）

```sh
# 1) 先装核心（按路由器架构选一个；aarch64 的各种 cortex 型号可用 --force-architecture）
opkg update
opkg install tsubasa_313.91-1_x86_64.ipk
# 或
opkg install --force-architecture tsubasa_313.91-1_aarch64_generic.ipk

# 2) 再装 LuCI 插件（全架构通用）
opkg install luci-app-tsubasa_313.91-1_all.ipk
```

### OpenWrt 25.12 及更新（apk）

25.12 起 OpenWrt 把包管理器从 opkg 换成了 apk，ipk 装不上，
要用 Release 里的 `.apk`。本地包没有签名，安装要加
`--allow-untrusted`（LuCI 网页上传装不了，用命令行）：

```sh
apk update
# 1) 先装核心（按路由器架构选一个）
apk add --allow-untrusted ./tsubasa-313.91-r1-x86_64.apk
# 或
apk add --allow-untrusted ./tsubasa-313.91-r1-aarch64_generic.apk

# 2) 再装 LuCI 插件（全架构通用）
apk add --allow-untrusted ./luci-app-tsubasa-313.91-r1.apk
```

不想装核心 ipk 也可以：只装 LuCI 插件，进 **服务 → Tsubasa** 点
「更新核心」，它会按本机架构从 GitHub Releases 下载官方
`tsubasa-tun` 并校验 SHA256 后安装到 `/usr/bin/tsubasa-tun`
（前提是路由器能访问 GitHub）。

ARM 32 位、mips 等架构官方没有预编译核心，需要用 Go 1.27.5+
自行编译 `cmd/tsubasa-tun` 后放到 `/usr/bin/tsubasa-tun`。

## 用法

### 1. VPS 上先起服务端

```sh
TSUBASA_PASSWORD='换成你的长随机密码' \
  tsubasa-tun -mode server -tun-addr 10.9.0.1/24 -gateway -fec -streams -multi
```

放行 UDP 15300 端口（或你改的端口）。`-streams` 供 yamabiko
客户端（单独项目 openwrt-yamabiko）走 TCP 流模式；只用本插件的
逐包客户端时不开也可以。

### 2. 路由器上填客户端

LuCI **服务 → Tsubasa**：

- 启用：开
- 模式：客户端（路由器 → VPS）
- 服务器地址：`你的VPS域名或IP:15300`
- 密码：和服务端一致
- 隧道地址：`10.9.0.2/24`
- 路由：`0.0.0.0/0`（全局）；只走部分网段就填 CIDR 列表
- FEC：开（两端都要开）
- 并行路由数：4（丢包重可试 8）
- 局域网设备走隧道：开（手机/电脑才会走隧道）

保存并应用后看状态是否为「运行中」，再在局域网设备上测速 /
看 YouTube 晚高峰是否还卡。

也可以直接改 UCI：

```sh
uci set tsubasa.main.enabled='1'
uci set tsubasa.main.mode='client'
uci set tsubasa.main.server='vps.example.com:15300'
uci set tsubasa.main.password='换成你的长随机密码'
uci commit tsubasa
/etc/init.d/tsubasa enable
/etc/init.d/tsubasa restart
logread | grep -i tsubasa
```

### 服务端模式（路由器当落地）

模式选「服务端」，隧道地址改 `10.9.0.1/24`，网关 / streams /
多客户端保持开，插件会自动放行监听的 UDP 端口。

## 它做了什么 / 没做什么

- 插件用 procd 托管 `tsubasa-tun`，密码通过环境变量传入，不出现在 `ps` 里；
  `/etc/config/tsubasa` 权限为 600。
- 客户端模式下，插件额外加了一张 nft 表 `inet tsubasa`：
  LAN → 隧道转发放行 + 出隧道口 masquerade，服务停止时自动删除。
  核心本身只管路由器自己的路由，不管局域网设备，所以这一步是必需的。
- **客户端为 tsubasa-tun 逐包模式。** 需要 TCP 流模式 + 国内直连
  分流时，改装单独项目 openwrt-yamabiko（与本插件只装一个）。
- FEC 会多用带宽：线路越差，修复包越多。流量计费的 VPS 注意用量。
- 只填 IPv4 路由时 IPv6 可能直连。家里有 IPv6 又在意的话，
  要么关掉 LAN 的 IPv6，要么隧道地址带 IPv6 且路由加 `::/0`。
- DNS：局域网设备用路由器做 DNS 时，路由器上游查询会走隧道；
  设备自己写死 DNS 时，查询作为普通流量走隧道（全局模式下）。

## 排查

```sh
/usr/libexec/tsubasa-ctl status   # 是否运行、核心版本、TUN 流量
/usr/libexec/tsubasa-ctl log      # 最近日志
ip addr show tsub0
ip route
nft list table inet tsubasa
```

常见问题：

- **状态未运行**：多半是密码为空、服务器地址没填，或核心没装。
  看日志第一行报错。
- **路由器能通、手机不通**：确认「局域网设备走隧道」开着，
  局域网接口名对不对（默认 `br-lan`）。
- **能连上但还是慢**：先确认服务端开了 `-fec` 且两端密码一致；
  再试并行路由数 8、传输方式「自动」；晚高峰和白天各测一次对比。
  如果 VPS 本身带宽就小，换什么隧道都没用。

## 从源码构建（OpenWrt buildroot / SDK）

把 `luci-app-tsubasa/` 和 `tsubasa/` 放进 feeds 或 `package/` 下：

```sh
./scripts/feeds update -a && ./scripts/feeds install -a
make menuconfig   # Network -> VPN -> tsubasa；LuCI -> Applications -> luci-app-tsubasa
make package/tsubasa/compile package/luci-app-tsubasa/compile V=s
```

核心包是重新打包官方预编译二进制（已固定 SHA256），因为上游需要
Go 1.27.5+，OpenWrt feeds 里的 Go 版本还不够。

不用 buildroot 直接打包：

```sh
# ipk（24.10 及更早）
CORE_X64=/path/to/tsubasa-tun-amd64 \
CORE_ARM64=/path/to/tsubasa-tun-arm64 \
  sh scripts/build-ipk.sh dist

# apk（25.12+，需要 apk-tools 3.x 的 apk 命令）
APK_BIN=/path/to/apk \
CORE_X64=/path/to/tsubasa-tun-amd64 \
CORE_ARM64=/path/to/tsubasa-tun-arm64 \
  sh scripts/build-apk.sh dist
```

## 卸载

```sh
/etc/init.d/tsubasa stop
/etc/init.d/tsubasa disable
opkg remove luci-app-tsubasa tsubasa   # 24.10 及更早
apk del luci-app-tsubasa tsubasa       # 25.12+
```
