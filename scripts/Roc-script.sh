#!/bin/bash

# 1. 修改默认管理 IP (192.168.2.1)
sed -i 's/192.168.1.1/192.168.2.1/g' package/base-files/files/bin/config_generate

# 2. 移除所有不再需要的包源码
rm -rf feeds/luci/applications/luci-app-3cat
rm -rf feeds/luci/applications/luci-app-passwall
rm -rf feeds/luci/applications/luci-app-smartdns
rm -rf feeds/luci/applications/luci-app-sqm
rm -rf feeds/luci/applications/luci-app-wol
rm -rf feeds/luci/applications/luci-app-frpc
rm -rf feeds/luci/applications/luci-app-frps
rm -rf feeds/luci/applications/luci-app-samba4
rm -rf feeds/luci/applications/luci-app-aria2
rm -rf feeds/luci/applications/luci-app-wechatpush
rm -rf feeds/luci/applications/luci-app-ttyd
rm -rf feeds/luci/applications/luci-app-watchcat
rm -rf feeds/luci/applications/luci-app-argon-config
rm -rf feeds/luci/themes/luci-theme-aurora
rm -rf feeds/packages/net/open-app-filter
rm -rf feeds/packages/net/ariang

# 3. 彻底清理 PassWall 的依赖组件 (释放空间)
rm -rf feeds/packages/net/{xray-core,v2ray-geodata,sing-box,chinadns-ng,dns2socks,hysteria,ipt2socks,microsocks,naiveproxy,shadowsocks-libev,shadowsocks-rust,shadowsocksr-libev,simple-obfs,tcping,trojan-plus,tuic-client,v2ray-plugin,xray-plugin,geoview,shadow-tls}

# 4. 更新 Golang 版本 (先校验拉取成功再替换，避免误删)
rm -rf temp_pkg
if git clone --depth=1 -b master --single-branch --filter=blob:none --sparse https://github.com/laipeng668/packages temp_pkg; then
    (
        cd temp_pkg && git sparse-checkout set lang/golang
        if [ -d "lang/golang" ]; then
            rm -rf ../feeds/packages/lang/golang
            mv -f lang/golang ../feeds/packages/lang/golang
            echo "[OK] Golang 已更新"
        elif [ -d "golang" ]; then
            rm -rf ../feeds/packages/lang/golang
            mv -f golang ../feeds/packages/lang/golang
            echo "[OK] Golang 已更新"
        else
            echo "[WARN] 未检出 lang/golang，保留原有 Golang 版本"
        fi
    )
    rm -rf temp_pkg
else
    echo "[WARN] 克隆 laipeng668/packages 失败，保留原有 Golang 版本"
fi

# 5. 安装 OpenClash (直接放入 package 目录)
rm -rf package/luci-app-openclash
git clone --depth=1 https://github.com/vernesong/OpenClash package/luci-app-openclash

# 6. 重新建立 packages feed 的索引
./scripts/feeds install -a -p packages

# 7. 双机型硬件魔改适配（均已改 1GB 内存 + 无 WiFi；ZN-M2 额外使能 USB3.0 + USB2.0）
python3 - <<'PY'
import re
import sys
from pathlib import Path

mem_block = """
	/* 1GB 内存硬改：显式声明 1GB，内核不再只使用前 512MB */
	memory@40000000 {
		device_type = "memory";
		reg = <0x0 0x40000000 0x0 0x40000000>;
	};"""

def disable_wifi_in_dts(text: str, name: str) -> str:
    if re.search(r'&wifi\s*\{', text):
        return re.sub(r'(&wifi\s*\{[^}]*?)status\s*=\s*"okay"\s*;', r'\1status = "disabled";', text, count=1, flags=re.S)
    print(f"[WARN] {name} 未找到 &wifi 节点，跳过 WiFi 禁用")
    return text

# --- 7.1 适配兆能 ZN-M2（1GB 内存 / 无 WiFi / USB3.0 + USB2.0） ---
dts_m2 = Path("target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq6000-m2.dts")
if not dts_m2.exists():
    sys.exit("[ERR] 未找到 ipq6000-m2.dts，上游仓库结构可能已变更")

text = dts_m2.read_text(encoding="utf-8")
anchor_m2 = 'compatible = "zn,m2", "qcom,ipq6018";'
if anchor_m2 not in text:
    sys.exit("[ERR] ipq6000-m2.dts 中未找到 zn,m2 的 compatible，无法定位插入点")

if "memory@40000000" not in text:
    text = text.replace(anchor_m2, anchor_m2 + "\n" + mem_block, 1)

common_dtsi = Path("target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq6018-common.dtsi")
usb_ready = False
if common_dtsi.exists():
    ctext = common_dtsi.read_text(encoding="utf-8")
    usb_ready = bool(re.search(r'&usb3\s*\{[^}]*status\s*=\s*"okay"', ctext, re.S))

if not usb_ready and "&usb3" not in text:
    text += """
/* USB3.0 / USB2.0 加装：使能控制器与 PHY（5V 供电为硬改直供，无需 GPIO 描述） */
&usb2 {
	status = "okay";
};

&usb3 {
	status = "okay";
};

&qusb_phy_0 {
	status = "okay";
};

&qusb_phy_1 {
	status = "okay";
};

&ssphy_0 {
	status = "okay";
};
"""

text = disable_wifi_in_dts(text, "ipq6000-m2.dts")
dts_m2.write_text(text, encoding="utf-8")
print("[OK] ipq6000-m2.dts 已按 1GB 内存 / 无 WiFi / USB3.0 改写")

# --- 7.2 适配奇虎 360V6（1GB 内存 / 无 WiFi） ---
dts_360 = Path("target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq6000-360v6.dts")
if dts_360.exists():
    text_360 = dts_360.read_text(encoding="utf-8")
    if "memory@40000000" not in text_360:
        compat_match = re.search(r'(compatible\s*=\s*"[^"]*360[^"]*"[^;]*;)', text_360)
        if compat_match:
            anchor_360 = compat_match.group(1)
            text_360 = text_360.replace(anchor_360, anchor_360 + "\n" + mem_block, 1)
        else:
            print("[WARN] ipq6000-360v6.dts 未匹配到板级 compatible，跳过 1GB 内存节点注入")
    text_360 = disable_wifi_in_dts(text_360, "ipq6000-360v6.dts")
    dts_360.write_text(text_360, encoding="utf-8")
    print("[OK] ipq6000-360v6.dts 已处理")
else:
    print("[WARN] 未找到 ipq6000-360v6.dts，跳过 360V6 DTS 修改")

# --- 7.3 移除双机型的板级 WiFi 校准数据包，节省固件体积 ---
mk_path = Path("target/linux/qualcommax/image/ipq60xx.mk")
if mk_path.exists():
    mk = mk_path.read_text(encoding="utf-8")
    mk = mk.replace("DEVICE_PACKAGES := ipq-wifi-zn_m2", "DEVICE_PACKAGES :=")
    mk = mk.replace("DEVICE_PACKAGES := ipq-wifi-qihoo_360v6", "DEVICE_PACKAGES :=")
    mk_path.write_text(mk, encoding="utf-8")
    print("[OK] ipq60xx.mk 已移除 zn_m2 与 qihoo_360v6 的无线校准包")
PY

# 8. 校验 DTS 改写结果，避免编译出内存/WiFi 不符的固件
DTS_M2=target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq6000-m2.dts
grep -F -q 'memory@40000000' "$DTS_M2" || { echo "[ERR] ZN-M2 DTS 1GB 内存节点写入失败"; exit 1; }
grep -E -A5 '&wifi\s*\{' "$DTS_M2" | grep -F -q 'status = "disabled"' || { echo "[ERR] ZN-M2 DTS 中 WiFi 未成功禁用"; exit 1; }
echo "--- ZN-M2 DTS 关键片段 ---"
grep -F -n 'memory@40000000' -A3 "$DTS_M2"
grep -E -n '&wifi\s*\{' -A3 "$DTS_M2"

DTS_360=target/linux/qualcommax/files/arch/arm64/boot/dts/qcom/ipq6000-360v6.dts
if [ -f "$DTS_360" ]; then
    grep -F -q 'memory@40000000' "$DTS_360" || { echo "[ERR] 360V6 DTS 1GB 内存节点写入失败"; exit 1; }
    if grep -E -q '&wifi\s*\{' "$DTS_360"; then
        grep -E -A5 '&wifi\s*\{' "$DTS_360" | grep -F -q 'status = "disabled"' || { echo "[ERR] 360V6 DTS 中 WiFi 未成功禁用"; exit 1; }
    fi
    echo "--- 360V6 DTS 关键片段 ---"
    grep -F -n 'memory@40000000' -A3 "$DTS_360"
    grep -E -n '&wifi\s*\{' -A3 "$DTS_360" || true
fi