# 音视频分离（右键菜单原型）

给 Windows 11 的视频文件加一个「音视频分离」右键项：点击后在**原目录**生成

- `<原名> (静音)<原扩展名>` —— 去掉音轨的视频
- `<原名><音频扩展名>` —— 单独的音轨（按编码自动选容器）

全程 `ffmpeg -c copy`，不重新编码：速度快、无损，HDR / 字幕 / 章节都保留。

## 前置

需要 `ffmpeg.exe` 和 `ffprobe.exe`，任选一种：

```powershell
winget install Gyan.FFmpeg
```

或者把两个 exe 放到本目录（或本目录的 `bin\` 下）。

脚本的查找顺序：环境变量 `AVSPLIT_FFMPEG` / `AVSPLIT_FFPROBE` → 脚本同目录 → winget Links 目录 → `C:\ffmpeg\bin` → PATH。

## 安装 / 卸载

在 `tools\avsplit` 目录打开 PowerShell（不是双击 .ps1，双击会用记事本打开）：

```powershell
# 注册菜单（HKCU，无需管理员；只对本次进程放宽执行策略，不改系统设置）
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1

# 移除菜单
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -Uninstall
```

如果脚本是从网上下载的，先解除锁定：

```powershell
Get-ChildItem -Filter *.ps1 | Unblock-File
```

只想要部分格式：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\install.ps1 -Extension .mp4,.mkv,.mov
```

> Windows 11 会把传统注册表菜单项收进**「显示更多选项」**，这是系统限制：一级菜单只认带包标识的 `IExplorerCommand`（需要 MSIX 打包 + 签名）。
> 临时方案：右键后按 **Shift+F10** 直接出经典菜单。

## 使用

右键视频 →「显示更多选项」→「音视频分离」。

多选时 Explorer 会为每个文件起一个进程（`MultiSelectModel=Document`，上限 15 个），每个文件一个控制台窗口。

## 输出规则

| 输入 | 输出 |
| --- | --- |
| `a.mp4`（AAC） | `a (静音).mp4`、`a.m4a` |
| `a.mkv`（Opus） | `a (静音).mkv`、`a.opus` |
| `a.mov`（PCM） | `a (静音).mov`、`a.wav` |
| `a.flv`（AAC） | `a (静音).flv`、`a.m4a` |

- 音频容器按编码选择：aac/alac → `.m4a`，mp3 → `.mp3`，opus → `.opus`，vorbis → `.ogg`，flac → `.flac`，ac3/eac3/dts/truehd → 对应格式，pcm → `.wav`，其他 → `.mka`。
- 同名文件已存在时自动加 ` (2)`、` (3)`，不会覆盖。
- 无声视频优先沿用原容器；写不进去（如 `.rmvb`）会自动改用 `.mkv` 重试。
- 文件本来没有音轨 → 跳过并提示，不会生成重复文件。
- 多音轨 → 只提取第一条，并提示。

## 调试

- 日志：`%LOCALAPPDATA%\ToolboxAVSplit\avsplit.log`（超过 2 MB 自动轮转）。
- 命令行直接跑：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\avsplit.ps1 'D:\video\a.mp4' -NoPause
```

- 指定 ffmpeg：

```powershell
$env:AVSPLIT_FFMPEG = 'D:\tools\ffmpeg.exe'
$env:AVSPLIT_FFPROBE = 'D:\tools\ffprobe.exe'
```

## 维护注意

两个 `.ps1` 必须保持 **UTF-8 with BOM** 保存。PowerShell 5.1 对无 BOM 的脚本按系统 ANSI 代码页（中文系统为 GBK）解析，中文会变成乱码并导致语法错误。VS Code 右下角选 `UTF-8 with BOM` 即可。

## 已知限制

- 只做流复制，不做转码：音频编码与目标容器不兼容时会退回 `.mka`，而不是转成 AAC。
- 控制台窗口会显示 ffmpeg 的原生进度；没有单独的图形进度条。
- 输出边写边显示文件，中途强制结束会留下半截文件（脚本失败时会自行删除）。
- 目标目录只读、网络盘、OneDrive 占位文件未做特殊处理，失败会在控制台和日志里说明。
- 分发 `ffmpeg` 需遵守其 GPL/LGPL 许可；自用可忽略。

## 后续升级路线

1. 换成独立小工具（Rust / C#），补图形进度、toast 通知、一次处理全部选中项。
2. 需要一级右键菜单：`IExplorerCommand` + 稀疏 MSIX 包（自签名证书 + 安装器），或先用 Nilesoft Shell 过渡。
