<div align="center">
  <img src="Resources/AppIcon.png" width="118" alt="DeepDrop" />
  <h1>DeepDrop</h1>
  <p>把文件拖进第四层文件夹，只用一次拖放。</p>
  <p><a href="https://github.com/Yipalex/DeepDrop/actions/workflows/ci.yml"><img alt="macOS build" src="https://github.com/Yipalex/DeepDrop/actions/workflows/ci.yml/badge.svg"></a>
  <a href="LICENSE"><img alt="MIT" src="https://img.shields.io/badge/license-MIT-287ac0"></a>
  <img alt="macOS 13+" src="https://img.shields.io/badge/macOS-13%2B-333333"></p>
</div>

> **致敬 David Oti**<br>
> DeepDrop 的交互灵感来自 [David Oti 在 X 上分享的创意（@iamdavidoti）](https://x.com/iamdavidoti)。看到他演示怎样把文件一路拖进深层文件夹，我就想在自己的 Mac 上用上这个功能。没有他的创意，就没有 DeepDrop。谢谢 David！
>
> 这是独立实现的免费开源项目，与 David Oti 没有隶属关系。

![将文件沿玻璃菜单拖入第四层目录，完成后显示撤销提示](docs/DeepDrop.gif)

[下载最新版](https://github.com/Yipalex/DeepDrop/releases/latest) · [观看高清演示](docs/DeepDrop.mp4) · [下载与安装](#安装) · [参与开发](CONTRIBUTING.md)

演示动画使用虚构的目录和文件。DeepDrop 使用 Swift 和 AppKit 开发，运行时不需要联网或登录账号。

新版菜单会从选中行向外展开，相邻层级由一段弧形磨砂玻璃连接。将文件松放在连接处会投放到对应的子文件夹。参见[新版演示片制作方法](docs/Film.md)。

## 两种用法

**拖放文件**　在桌面或访达中拖起文件，悬停在目标文件夹上。保持按下，沿弹出的菜单逐层移动，松手即可投放。在末层可以预览已有文件和新文件的落点。按 Esc 取消。

**预览文件夹**　按住 ⌥ Option，把指针移到文件夹上，沿菜单查看各层。只想看一眼，松开 Option 即可。要打开某一层，在弹出的菜单中按下鼠标，滑到目标再松开。末层文件列表只打开所在文件夹，不会执行文件。

**输入查找**　首层展开即可输入，移入子菜单后在该层筛选文件夹。可输入中文、英文、完整拼音或拼音首字母，例如输入 `khzl` 查找「客户资料」。按住 Option 预览时可直接用字母。Esc 清空当前搜索，空查询时再次按 Esc 退出。文件夹以外的末层预览不参与筛选。

**数字徽标**　表示该文件夹及下级目录中的普通文件总数，跳过隐藏项目、符号链接和应用包。只为菜单可见行在后台统计，本机结果缓存 15 秒，投放和撤销后失效。空目录、超时、不可读、网络目录及部分受保护位置不会显示数字，因此没有数字不一定表示空目录。

| 操作 | 结果 |
| --- | --- |
| 同一磁盘卷内拖放 | 移动文件 |
| 拖放时按住 Option，或跨卷拖放 | 复制文件 |
| 目标已存在同名项目 | 保留原件，为新文件追加 (2)、(3) 等编号 |
| 指针停在长菜单上、下边缘 | 滚动浏览 |

有子文件夹时优先列出子文件夹，末层预览最近修改的最多 20 个文件。隐藏项目、符号链接和应用包不会作为下级目录展开。成功投放后，半透明提示条会停留 4 秒。点「在访达中显示」可选中投放的项目。点「撤销」可将移动的项目送回原处，或将复制的副本移到废纸篓。原位置重名时不会覆盖。提示关闭或开始下一次操作后，无法再通过此提示撤销。操作不进入访达的撤销历史。多选时逐项执行，失败会提示，已成功的项目会保留。网络共享与云端占位文件尚未全面验证。

## 安装

最低部署目标为 macOS 13。在 Apple Silicon、macOS 27.3.1 上构建和测试。

**直接下载**　前往 [GitHub Releases](https://github.com/Yipalex/DeepDrop/releases/latest)，下载适用于 Apple Silicon 的 arm64 ZIP。退出旧版，解压并将 DeepDrop.app 移至「应用程序」。公开安装包为临时签名，未经 Apple 公证，macOS 可能阻止首次启动。更新后可能需要重新授权。

**从源码构建**　需安装 Xcode 或 Swift 5.9 及以上版本的命令行工具。

```sh
git clone https://github.com/Yipalex/DeepDrop.git
cd DeepDrop
swift test
bash build.sh --release
open DeepDrop.app
```

默认生成本机架构的临时签名应用，未经 Apple 公证。需要固定签名身份时可通过环境变量 `CODE_SIGN_IDENTITY` 指定本地证书。更新前请退出旧版，签名变化可能需要重新授权。

### 权限

首次打开会显示权限引导。以后可通过菜单栏的「管理权限」重新打开。

1. **访达识别**。macOS 27.3 及以上点击「去授权访达…」直达「系统设置 → 隐私与安全 → 系统与 App 保护覆盖」。点击 DeepDrop 右侧的详情按钮，只选择访达。若列表中没有 DeepDrop，点击 ＋ 添加。不同版本同名时，可用「定位当前版本」确认正在运行的应用。macOS 13 至 27.2 在「辅助功能」里管理，没有按目标 App 授权的选项。
2. **常用位置（可选）**。勾选常用的桌面、下载或文稿，点「检查所选位置」。DeepDrop 依次尝试读取所选目录，不保留目录内容。系统可能按位置分别确认。未选的位置留到使用时再询问。拒绝后可从「管理文件与文件夹」调整，再次检查。

无需完全磁盘访问、录屏、照片图库或通知权限。投放提示由 App 自己显示。固定签名有助于系统在更新后识别同一个应用。

如果曾授予控制所有 App 的权限，更新不会自动缩小旧授权，请在系统设置中手动调整。

### 隐藏菜单栏图标

点击菜单栏的向下箭头，选择 **设置…**，取消勾选 **在菜单栏显示 DeepDrop 图标**。隐藏后拖放和预览仍然有效。再次打开正在运行的 DeepDrop.app 会显示设置窗口，可恢复图标或退出。若应用尚未运行，先启动，再打开一次。

## 性能与隐私

空闲时不扫描目录，也不轮询鼠标位置。拖动文件或按住 Option 时才启动定位。菜单逐列绘制，切换分支会取消旧的目录扫描。应用默认不记录文件名，开发调试时的 `--verbose` 输出可能含有文件夹名称。

## 许可证

免费使用，采用 [MIT License](LICENSE)。允许修改、再分发和商业使用，分发副本或实质性部分时请保留版权和许可声明。
