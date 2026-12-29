# 参与开发

请从 main 建立分支，保持改动集中。提交前运行 `swift test` 和 `bash build.sh --release`。构建应用使用默认临时签名即可，无需在仓库保存开发证书、账号信息或签名配置。

涉及交互时，请用临时目录验证以下场景。

- 拖动文件进入四层目录，确认源与目标状态。用 Option 复制、同名文件和 Esc 取消各试一次。
- 按住 Option 预览，分别测试松开 Option 取消和松开鼠标打开目标。
- 隐藏菜单栏图标，重新打开应用恢复图标，确认登录启动偏好不受影响。

修改图标源文件后运行 `bash Tools/make-icon.sh` 同步生成 ICNS。请勿提交含私人信息的桌面截图、真实目录、日志或构建产物。若改动可能影响已有文件，说明失败行为与回退方式。

### 发布自动更新

在 Apple 芯片 Mac 上递增 Resources/Info.plist 中的 CFBundleVersion 和 CFBundleShortVersionString，运行 `bash Tools/package-update.sh`。仅发布者钥匙串中持有 com.ximo.deepdrop 对应的 Sparkle 私钥。请妥善备份密钥，不要提交到仓库。缺少匹配密钥时不要分发更新。自建分支请使用自己的公钥和订阅地址。

脚本在 dist/update-版本号 生成 ZIP 与 appcast.xml，使用应用内公钥核验清单和归档。把两者一同上传至 GitHub 草稿发布 v版本号，确认后再设为最新稳定版。不要在签名后编辑清单或重新压缩应用。检查 releases/latest/download/appcast.xml 能否访问，并用上一版本测试安装。Sparkle 更新签名与 Apple 开发者签名、公证相互独立。
