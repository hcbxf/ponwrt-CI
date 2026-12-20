# ponwrt-CI

参考 [VIKINGYFY/OpenWRT-CI](https://github.com/VIKINGYFY/OpenWRT-CI) 的云编译流程，
为 [pbs05/ponwrt](https://github.com/pbs05/ponwrt) 定制的 GitHub Actions 编译项目。

- 编译源码：`https://github.com/pbs05/ponwrt.git`（分支 `master`）
- 编译配置：`Config/5585f-cu.txt`、`Config/5585f-ct.txt`
- 目标设备：`airoha / an7581`，`fiberhome_hg5585f-cu`、`fiberhome_hg5585f-ct`

## 目录结构

```text
ponwrt-CI/
├── Config/
│   ├── 5585f-cu.txt            # 5585f-cu 完整 .config（不叠加 GENERAL.txt）
│   └── 5585f-ct.txt            # 5585f-ct 完整 .config（不叠加 GENERAL.txt）
├── Scripts/
│   └── Settings.sh           # 固件默认值调整（主机名、IP、WIFI、语言等）
├── .github/
│   ├── scripts/              # 构建环境准备、PON 移除与报告收集脚本
│   └── workflows/
│       ├── PONWRT-5585F.yml  # 5585f-cu 编译入口
│       ├── PONWRT-5585F-CT.yml # 5585f-ct 编译入口
│       ├── WRT-CORE.yml      # 公用编译核心
│       ├── Auto-Clean.yml    # 手动清理旧 Release / Workflow
│       └── Cache-Clean.yml   # 手动清理 Actions 缓存
└── LICENSE
```

## 编译流程

`PONWRT-5585F`（5585f-cu）和 `PONWRT-5585F-CT`（5585f-ct）调用公用核心 `WRT-CORE`，按以下顺序执行：

1. 安装编译依赖、准备磁盘空间
2. 克隆 `pbs05/ponwrt`
3. 恢复 `staging_dir`、`toolchain`、`ccache` 缓存
4. 更新并安装 feeds
5. 写入 `Config/5585f-cu.txt` 或 `Config/5585f-ct.txt`，执行 `Settings.sh` 调整默认值
6. 执行 `remove-pon.sh` 应用 `remove-pon.patch`，移除 HG5585F 系列 PON 驱动、DTS 节点/触发器及配置，保持光发射关闭和 PON LED 熄灭
7. 准备 Go/LLVM/Rust 主机工具链
8. 下载源码、并行编译（失败自动串行重试）
9. 打包固件并发布 GitHub Release

## 触发方式

仅支持手动触发：

- **编译固件**：在 Actions 页面选择 `PONWRT-5585F`（5585f-cu）或 `PONWRT-5585F-CT`（5585f-ct）→ `Run workflow`。
- **清理旧 Release / Workflow**：手动运行 `Auto-Clean`。
- **清理 Actions 缓存**：手动运行 `Cache-Clean`。

手动编译参数：

| 参数 | 说明 |
| --- | --- |
| `PACKAGE` | 临时追加插件配置，多个配置用换行分隔 |
| `TEST` | 仅生成配置文件并发布，不编译固件 |

`PONWRT-5585F-CT` 额外支持以下参数：

| 参数 | 说明 |
| --- | --- |
| `REPO` | 编译源码仓库，默认 `https://github.com/pbs05/ponwrt.git`，可选 `https://github.com/qwe-qaq/ponwrt.git` |
| `BRANCH` | 编译源码分支，默认 `master` |

## 使用说明

1. 将本目录推送到 GitHub 仓库的默认分支。
2. 仓库 `Settings → Actions → General` 中允许 Actions 写入仓库内容
   （Release 需要 `contents: write`，缓存清理需要 `actions: write`）。
3. 在 Actions 页面手动运行 `PONWRT-5585F` 或 `PONWRT-5585F-CT` 开始编译。

编译产物会以 `5585f-cu-pbs05-master-YY.MM.DD-HH.MM.SS` 或
`5585f-ct-pbs05-master-YY.MM.DD-HH.MM.SS` 为 Tag 发布在 Release 中，固件文件名形如
`...-pbs05-master-none-YY.MM.DD-HH.MM.SS.bin`，同时附带本次实际使用的 `.config`。

## 更新配置

在本地 ponwrt 源码目录中执行 `make menuconfig`，保存后把生成的 `.config`
覆盖到对应的 `Config/5585f-cu.txt` 或 `Config/5585f-ct.txt` 即可：

```bash
cp /path/to/ponwrt/.config Config/5585f-cu.txt
# 或 5585f-ct
cp /path/to/ponwrt/.config Config/5585f-ct.txt
```

本项目使用完整配置，不再叠加 `Config/GENERAL.txt`；
如需追加公共配置，可自行创建 `Config/GENERAL.txt`，核心会自动识别。
