# OpenWrt / LibWrt 云编译项目 (兆能 ZN-M2 & 奇虎 360V6 1GB 内存魔改 / 无 Wi-Fi 版)

本项目基于 **GitHub Actions** 实现自动化云端编译，面向已魔改 **1GB 内存** 且采用 **无 Wi-Fi** 方案的 **兆能 ZN-M2** 与 **奇虎 360V6**（`Qualcomm IPQ60XX`），其中 ZN-M2 同时适配了 **USB3.0/USB2.0** 支持。项目采用 `laipeng668/openwrt-6.x`（`25.12-nss` 分支）作为底层源码，集成高通 **NSS (Network Subsystem) v11.4** 硬件网络加速引擎与 **Linux 6.12.x** 内核。

## ⚠️ 刷机前必读（重要声明）

1. **纯有线固件（无 Wi-Fi 功能）**：

   * 编译配置已关闭无线协议栈与驱动/固件（如 `kmod-cfg80211`、`kmod-mac80211`、`kmod-ath11k`、`ath11k-firmware-ipq6018`、各类 `wpad`、`hostapd`、`wpa-supplicant`、`iw`），并在编译脚本中将设备树中的 `&wifi` 节点设为 `disabled`。

   * **固件不包含无线网络功能**，适合弱电箱主路由、纯有线网关或外接独立 AP 使用。

2. **1GB 内存依赖硬件魔改与 Bootloader 识别**：

   * 编译脚本已为 `zn_m2` 与 `qihoo_360v6` 对应的 DTS 显式声明 `memory@40000000` 为 **1GB**（`0x40000000 ~ 0x80000000`）。

   * 实际可用内存仍受 **U-Boot** 传递的 DDR 信息影响；若刷机后 `free -m` 仍显示 256MB/512MB，需检查或更换支持 1GB 的 U-Boot。

   * 本固件按两台机器均已魔改 **1GB 内存** 编译，**请勿在未改内存的原机刷入**。

3. **USB3.0 与供电（ZN-M2）**：

   * 固件已包含 `kmod-usb3`、`kmod-usb-dwc3`、`kmod-usb-dwc3-qcom` 及相关存储与文件系统驱动，并在必要时于 DTS 使能控制器与 PHY。

   * USB 5V 供电按 **硬改直供** 处理；若你的板子依赖 GPIO 控制 VBUS，需自行在设备树补充对应 regulator 与 `vbus-supply`。

4. **后台默认地址变更**：

   * 默认管理后台 IP 已修改为 **`192.168.2.1`**，刷机后请确保电脑处于 `192.168.2.x` 网段或通过 DHCP 获取 IP。

5. **默认无密码**：

   * 首次登录无需密码，进入系统后请及时在 **系统 -> 管理权** 设置登录密码。

## 📌 核心特性与技术架构

| 特性维度 | 详细配置说明 | 
| ----- | ----- | 
| **目标机型** | 兆能 ZN-M2 (`qualcommax_ipq60xx_DEVICE_zn_m2`) 与奇虎 360V6 (`qualcommax_ipq60xx_DEVICE_qihoo_360v6`)，均按 1GB 内存魔改 + 无 WiFi 适配 | 
| **源码仓库** | `https://github.com/laipeng668/openwrt-6.x.git` (分支: `25.12-nss`) | 
| **内核版本** | Linux `6.12.x` | 
| **硬件加速** | 高通 NSS 固件 `11.4` (`CONFIG_NSS_FIRMWARE_VERSION_11_4=y`) | 
| **内存** | DTS 显式 1GB（`memory@40000000`，size `0x40000000`），`ZRAM` 压缩（`LZ4`） | 
| **USB** | DWC3 USB3.0（SS）+ USB2.0，含 UASP 与外接存储文件系统支持 | 
| **无线** | 禁用无线相关组件与固件，DTS 中 `&wifi` 设为 `disabled` | 
| **编译器优化** | `-O3 -pipe -march=armv8-a+crypto+crc -mcpu=cortex-a53+crypto+crc -mtune=cortex-a53` | 
| **CPU 调速器** | 内核集成 6 种调度器 (`performance`、`powersave`、`userspace`、`ondemand`、`conservative`、`schedutil`) | 
| **软件包打包** | 编译后收集 `.apk` 软件包归档为 `IPQ60XX.Packages.tar.gz` | 
| **界面与语言** | 内置 `Argon` 主题 (`luci-theme-argon`) 与简体/繁体中文相关设置 | 

## 🛠️ 预装软件与精简清单

### 1. 已集成插件与工具

* **网络与代理核心**：

  * **OpenClash** (`luci-app-openclash`)：编译时拉取 `vernesong/OpenClash` 源码，并尝试更新 `Golang` 工具链，包含 `ruby`、`ruby-yaml`、`kmod-tun`、`ip-full`、`ipset`、`iptables-mod-tproxy`、`iptables-mod-extra`、`libcap-bin`、`coreutils-nohup` 等依赖。

  * **UPnP** (`luci-app-upnp`)：支持内网自动端口映射。

  * **动态域名解析** (`luci-app-ddns`)：支持 DDNS 动态域名更新。

* **系统与硬件管理**：

  * **CPU 调频** (`luci-app-cpufreq`)：查看频率与切换调速策略。

  * **磁盘管理** (`luci-app-diskman`)：管理外接分区、格式化与挂载。

  * **USB 存储链路**：`kmod-usb-storage`、`kmod-usb-storage-uas`、`kmod-usb-storage-extras`、`usbutils`，文件系统支持 `ext4`、`f2fs`、`vfat`、`exfat`、`ntfs3`，编码支持 `nls-cp437`、`nls-utf8`。

* **维护与测试工具**：

  * 终端与文件：`tmux`、`nano-full`、`openssh-sftp-server`

  * 状态与性能：`htop`、`btop`、`dmesg`、`coremark`、`autocore`

  * 磁盘工具：`fdisk`、`cfdisk`、`sgdisk`、`tune2fs`、`fstrim`、`hdparm`、`smartmontools-drivedb`

### 2. 源码清理与精简项

为减少冗余与冲突，自定义脚本（`scripts/Roc-script.sh`）在编译前会清理部分不需要的源码目录与依赖：

* **代理与组件**：`luci-app-passwall` 及相关代理核心/工具目录（如 `xray-core`、`sing-box`、`hysteria`、`v2ray-geodata`、`chinadns-ng`、`shadowsocks-rust`、`trojan-plus`、`tuic-client` 等）。

* **功能与服务**：`luci-app-3cat`、`luci-app-smartdns`、`luci-app-sqm`、`luci-app-wol`、`luci-app-frpc`、`luci-app-frps`、`luci-app-samba4`、`luci-app-aria2`、`ariang`、`luci-app-wechatpush`、`luci-app-ttyd`、`luci-app-watchcat`、`open-app-filter`。

* **主题与无线校准**：`luci-theme-aurora`、`luci-app-argon-config` 源码目录，以及 `ipq60xx.mk` 中的 `ipq-wifi-zn_m2` 与 `ipq-wifi-qihoo_360v6`。

## 🌐 默认登录信息

* **管理后台地址**：`http://192.168.2.1`

* **SSH 连接地址**：`ssh root@192.168.2.1`（端口 `22`）

* **默认用户名**：`root`

* **默认密码**：`无`（直接登录，建议登录后尽快修改密码）

## 📂 仓库文件结构说明

```
.
├── .github/
│   └── workflows/
│       └── IPQ60XX-LibWrt.yml   # GitHub Actions 云编译、配置校验与 Release 发布工作流
├── configs/
│   ├── IPQ60XX.config           # 目标平台、双机型、NSS 11.4 及禁用无线相关配置
│   └── General.config           # 编译优化、ZRAM、CPU 调速器、USB3.0/存储与插件配置
├── scripts/
│   └── Roc-script.sh            # 修改默认 IP、清理包源码、更新 Golang、拉取 OpenClash、改写并校验双机 DTS
├── LICENSE
└── README.md


```

## 🚀 云编译使用教程

### 第一步：准备仓库与权限

1. Fork 本仓库到你的 GitHub 账号下。

2. 进入仓库 **Settings -> Actions -> General**。

3. 在 **Workflow permissions** 中勾选 **Read and write permissions** 并点击 **Save**。

### 第二步：启动编译

1. 点击仓库顶部 **Actions**，在左侧选择 **`IPQ60XX-LibWrt`**。

2. 点击右侧 **`Run workflow`** 并确认运行。

3. 工作流配置了 `ccache` 与 `staging_dir` 缓存，首次编译耗时较长，后续配置和源码未大改时可复用缓存。

4. 编译前会执行 `Verify Feature Config` 检查无线项、双设备选项与 USB3.0 关键包状态，不符合预期会直接终止。

### 第三步：获取固件

编译完成后，产物会发布到仓库 **Releases**（Tag 为 `IPQ60XX`），常见文件包括：

* `*-zn_m2-squashfs-factory.ubi` / `*-qihoo_360v6-squashfs-factory.ubi`：对应机型首次刷机使用。

* `*-zn_m2-squashfs-sysupgrade.bin` / `*-qihoo_360v6-squashfs-sysupgrade.bin`：对应机型系统升级使用。

* `IPQ60XX.Packages.tar.gz`：编译产出的 `.apk` 软件包归档。

* `IPQ60XX.config`、`IPQ60XX.config.buildinfo`、`IPQ60XX.manifest`：配置与包清单备份。

## 🔧 进阶自定义修改指南

1. **开启定时编译**：编辑 `.github/workflows/IPQ60XX-LibWrt.yml`，取消 `schedule` 注释即可按 cron 定时触发。

2. **修改默认 IP**：编辑 `scripts/Roc-script.sh` 第 1 步中的 `192.168.2.1`。

3. **调整 DTS 内存声明**：编辑 `scripts/Roc-script.sh` 第 7 步中的 `memory@40000000` 节点大小，或交由 Bootloader 自行提供。

4. **恢复 Wi-Fi 功能**：需同步调整 `configs/IPQ60XX.config` 中的无线禁用项、`scripts/Roc-script.sh` 中的 `&wifi` 禁用与 `Verify Feature Config` 中的对应检查，以及 `ipq60xx.mk` 的 `DEVICE_PACKAGES`。

5. **增加插件**：在 `configs/General.config` 添加 `CONFIG_PACKAGE_xxx=y`，并确认 `scripts/Roc-script.sh` 未删除该包源码。

## 📋 刷机简要指引（1GB 魔改 + 无 Wi-Fi 版）

1. **首次刷入**：断电按住 Reset 通电约 8\~10 秒进入 U-Boot 恢复页，电脑设 `192.168.1.x` 静态 IP 访问 `192.168.1.1` 上传对应机型的 `*-squashfs-factory.ubi`；完成后改回 DHCP 并访问 `http://192.168.2.1`。

2. **固件升级**：在后台 **系统 -> 备份/升级** 上传对应机型的 `*-squashfs-sysupgrade.bin`。

3. **OpenClash 内核**：首次使用需在插件内下载或上传适配 `linux-arm64` 的内核文件。

## ✅ 刷机后验证清单

```
free -m                               # 确认内存识别情况（约 1000MB 左右）
ls /sys/class/ieee80211               # 无 WiFi 时通常为空
ps | grep -E 'hostapd|wpa_supplicant' # 确认无无线守护进程
dmesg | grep -i dwc3                  # 查看 DWC3 / USB 初始化日志
lsusb                                 # 查看已识别 USB 设备
cat /sys/bus/usb/devices/*/speed      # 5000 表示 USB 3.0 速率


```

## 🙏 鸣谢与开源许可

* 底层源码：[laipeng668/openwrt-6.x](https://github.com/laipeng668/openwrt-6.x)

* 代理插件：[vernesong/OpenClash](https://github.com/vernesong/OpenClash)

* 编译依赖脚本：[ophub](https://ophub.org)

* Release 发布动作：[ncipollo/release-action](https://github.com/ncipollo/release-action)

* 开源协议：[MIT License](LICENSE)