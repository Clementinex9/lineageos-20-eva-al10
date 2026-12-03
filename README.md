# LineageOS 20.0 (Android 13) One-Click Deployment for HUAWEI P9 (`EVA-AL10`)

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

面向 **华为 P9（`EVA-AL10` / Kirin 955 `hi3650`，EMUI 8.0 底包，已解锁 Bootloader）** 的 **LineageOS 20.0（Android 13）** 一键刷机部署套件，内置完整 GMS、持久化 8 GB ZRAM、Retrofitted Dynamic Partitions（为后续 LineageOS 21–24 预留动态分区升级空间），并随 Release 一并提供 **Android Custom Dual-Camera Filter App (`Aperture-P9-LeicaLUT.apk`)** 与适配补丁集。

> [!CAUTION]
> - 仅适用于 **已解锁 Bootloader 且处于 EMUI 8.0 分区布局** 的华为 P9（已在实机 `EVA-AL10` 上完成完整验证）。
> - **切勿擦除或覆写** `oeminfo`、`nvme`、`modemnvm*`、`secure_storage`、`frp`、`xloader`、`fastboot`、`dts`。
> - 首次刷机前强烈建议先在 LineageOS Recovery 中备份 `oeminfo`、`preavs`、`preas`、`cust`、`product`、`version`、`patch`（本仓库不包含任何个人机身备份或私有签名密钥）。

---

## 核心特性（实机验证通过）

- **Android 13 + 完整 GMS**：内置 MindTheGapps（`gms` / `vending` / `gsf`），`release-keys` 签名，匹配 `EVA-AL10` 认证指纹及 `verifiedbootstate=green`（兼容大小写 `ORANGE`/`orange` cmdline 伪装）。
- **持久化 8 GB ZRAM**：`8589934592 B`（`8.0 GiB`）、`lz4`、`max_comp_streams=8`、`vm.swappiness=100`、`vm.page-cluster=0`，整机重启自动生效。
- **硬件 TEE Keymaster 3.0 稳定工作**：修复 `system/keymaster` 0 字节 `Update/Finish` 指针传参导致的华为 TEE `-41` 崩溃与 `/sec_storage` 挂载问题，实测 `hisi_km_finish success`，重启解密零崩溃。
- **Retrofitted Dynamic Partitions（为 LineageOS 24 预留空间）**：
  - 将 `cust`、`odm`、`preas`、`product`、`system`、`vendor` 合并为 `3.012 GiB` 动态分区池（`super` = `system`），`/metadata` 挂载于 `preavs`，带 `fastbootd`。
  - 当前 `system` + `vendor` + `odm` 总占用 `~2.80 GiB`，**剩余 `212+ MiB` 动态分区余量**，后续跨版本升级只需保留相同动态分区布局与签名密钥即可直接 `adb sideload`。
- **全核心硬件就绪**：Wi-Fi（2.4 GHz / 5 GHz，含 `nvram43455_hw_eva_TUCL.txt` 等校准配置）、蓝牙、前后双摄（`vndk-26` ICU 58 修复 `CameraDaemon` + `libskia.so`）、基带、17 颗传感器、指纹、NFC、DRM HAL。

---

## 相机与图形库文件说明（Release 附件）

| 文件名 | 用途说明 |
| :--- | :--- |
| `Aperture-P9-LeicaLUT.apk` | **Custom Dual-Camera Filter App**（基于 `org.lineageos.aperture` 定制，内置 `libaperture_rawlens.so` 多帧计算摄影与 11 款 3D LUT 胶片/徕卡滤镜：`leica_dawn`、`leica_smooth`、`fuji_classic_chrome`、`fuji_classic_neg`、`fuji_eterna`、`fuji_nostalgic_neg`、`gr_negative`、`sony_fl`、`sony_fl2`、`sony_fl3`、`sony_in`） |
| `libui-system64-eva.so` | 与本 ROM 匹配的 `/system/lib64/libui.so` 独立二进制（`arm64-v8a`） |
| `libui-vndk33-eva.so` | 与本 ROM 匹配的 VNDK v33 `/apex/com.android.vndk.current/lib64/libui.so`（`arm64-v8a`） |

---

## 一键部署刷机教程

### 1. 准备工具与下载 Release 文件

1. 在电脑安装 [Android SDK Platform Tools](https://developer.android.com/tools/releases/platform-tools)（确保 `adb` 与 `fastboot` 在系统 `PATH` 中）。
2. 从本仓库 **[Releases](../../releases)** 下载：
   - `lineage-20.0-eva-GMS-8GZRAM-signed.zip.part.00` ~ `part.05`（6 个约 `200 MiB` 分卷，共约 `1.1 GiB`；一键脚本会自动合并并校验 SHA-256）
   - `eva-al10-los20-oneclick-bundle.zip`（内含 `images/`、`scripts/`、`Aperture-P9-LeicaLUT.apk`、`libui-*.so`、`patches/` 与 `SHA256SUMS.txt`）
3. 将 `eva-al10-los20-oneclick-bundle.zip` 解压到一个目录，并将下载的 `.part.00` ~ `.part.05` 分卷文件放入同一根目录（或手动合并：`cat lineage-20.0-eva-GMS-8GZRAM-signed.zip.part.* > lineage-20.0-eva-GMS-8GZRAM-signed.zip`），目录结构如下：
   ```text
   lineageos-20-eva/
   ├── lineage-20.0-eva-GMS-8GZRAM-signed.zip
   ├── Aperture-P9-LeicaLUT.apk
   ├── libui-system64-eva.so
   ├── libui-vndk33-eva.so
   ├── SHA256SUMS.txt
   ├── images/
   │   ├── boot.img
   │   ├── boot_ramdisk.img
   │   ├── recovery.img
   │   ├── recovery_vendor.img
   │   └── super_empty.img
   └── scripts/
       ├── deploy-all.sh / deploy-all.bat
       └── install-camera.sh / install-camera.bat
   ```

### 2. 运行一键部署脚本

- **Linux / macOS**：
  ```bash
  chmod +x scripts/*.sh
  ./scripts/deploy-all.sh
  ```
- **Windows**：
  双击或在终端运行 `scripts\deploy-all.bat`。

脚本会自动完成以下步骤：
1. 若设备处于 Fastboot 模式，自动刷入已签名的 `kernel`（`boot.img`）、`ramdisk`（`boot_ramdisk.img`）、`recovery_ramdisk`（`recovery.img`）与 `recovery_vendor`（`recovery_vendor.img`）。
2. 提示你手动进入 LineageOS Recovery（**拔线 -> 长按 `音量上 + 电源` 直至进入 LineageOS Recovery -> 插回数据线**）：
   - **首次从 EMUI 8 刷入**：点击 `Factory reset -> Format data/factory reset -> Format data`。
   - **已有本机同密钥 LineageOS 20 升级**：可跳过清空步骤（Dirty Flash 保留数据）。
   - 返回主菜单点击 `Apply update -> Apply from ADB`。
3. 自动检测 `sideload` 状态并执行 `adb sideload lineage-20.0-eva-GMS-8GZRAM-signed.zip`，随后重启进入 Android 13。
4. 在设置中开启 **USB 调试** 后按回车，脚本会自动执行 `adb install -r Aperture-P9-LeicaLUT.apk` 并验证 8 GB ZRAM 与系统属性。

### 3. 仅安装自定义双摄滤镜相机

若你已经运行本系统或兼容构建，只需安装 `Aperture-P9-LeicaLUT.apk`：
- Linux / macOS：`./scripts/install-camera.sh`
- Windows：`scripts\install-camera.bat`

---

## 仓库目录结构与源码补丁

- `scripts/`：跨平台一键刷机脚本与相机安装脚本
- `patches/`：按仓库拆分导出的纯净 `git format-patch` 补丁集与 Local Manifest（`p9-eva.xml`）：
  - `patches/device-eva/`：机型树配置、`EVA` 相机配置与 Wi-Fi NVRAM 列表
  - `patches/device-hi3650-8-common/`：Retrofitted Dynamic Partitions、8 GB ZRAM、TEE 启动时序、`vndk-26` ICU 58、`/sec_storage` 挂载修复
  - `patches/kernel-hi3650-8/`：大小写兼容 `verifiedbootstate=green` 伪装与 `tzdriver` hash 更新
  - `patches/kernel-configs/`：Android 4.4.23 VINTF 兼容矩阵适配
  - `patches/hardware-interfaces/`：Keymaster 3.0 重试与安全兜底
  - `patches/hardware_huawei/`：移除冲突的 EMUI 9 子目录
  - `patches/system-keymaster/`：Keymaster2 零长度缓冲区 `nullptr` 修复
- `SHA256SUMS.txt`：所有 Release 文件的 SHA-256 校验清单

---

## License

本项目遵循 [MIT License](LICENSE) 开源（专有厂商二进制需由设备所有者自行从合法系统固件提取）。
