# Lab 2 · 产品故事：用 CLI 把官网变成竖屏视频

[简体中文](README.md) | [繁體中文](README.traditional.md)

**故事：** 小游戏赢得了同事的兴趣。接下来，工作室请你为 Surface Laptop Ultra 做一段适合手机观看的产品短片。你不负责发明产品参数，而是把有来源的事实讲清楚。

按照最终要求，本 Lab **只生成 HyperFrames composition 和视频，不构建额外网页、播放界面或产品管理界面**。2026-12-08 复跑使用已核实的官方资料与手写分镜；Python 负责来源记录、素材准备和规格验收，真正的渲染由 **HyperFrames CLI** 完成。

**目标：** `1080×1920`、`9:16`、`30fps`、`120 秒`，共 6 个各 20 秒的镜头；使用 `edge-tts` 的晓晓普通话女声合成旁白，并导出字幕文件。模型为 GPT-6 Luna，工作方式为 **Plan → 审阅 → Autopilot**。

所有命令默认在课程根目录执行；步骤 5 会明确进入 `film` 目录。

## 步骤 0 · 先教会 Copilot 做视频：安装 HyperFrames Skills

> 如果第 0 章已经运行过 `scripts/setup.sh` / `scripts\setup.ps1`（没有加跳过参数），Skills 和 Lab 2 的 npm 依赖已经装好，下面的命令可以只运行 `copilot plugin list` 确认。

**为什么：** 提示词只描述“要什么”；Skill 是可复用的“做法说明书”，告诉 Copilot HyperFrames 的规则（时间轴注册、`data-*` 属性、渲染与检查命令）。`Lab2/Code/film/AGENTS.md` 也要求先用 Skills 再改 composition。

在终端运行（macOS 与 Windows PowerShell 命令相同）：

```bash
copilot plugin marketplace add heygen-com/hyperframes
copilot plugin install hyperframes@hyperframes
copilot plugin list
```

然后在 App 打开 **Customize**，确认能看到 `hyperframes` 的 Skills。看不到时先重启 App；仍看不到再在 `Lab2/Code/film` 目录运行 `npx hyperframes skills update`（项目内安装）。

| Skill | 管什么 | 本 Lab 是否用到 |
|---|---|---|
| `/hyperframes` | 总入口：判断该走哪个工作流，讲清 composition、时间轴和 `data-*` 规则 | 是 |
| `/hyperframes-cli` | `check`、`preview`、`render` 等命令行用法 | 是 |
| `/media-use` | 产品图片与素材的处理方式 | 是 |
| `/hyperframes-registry` | 安装现成的动画块和组件 | 可选 |
| `/figma`、`/slideshow`、`/remotion-to-hyperframes`、`/reverse-any-video`、`/style-sampling` | 其他场景 | 否 |

以上是 hyperframes 插件 v0.9.96 安装的 9 个 Skills。`Lab2/Code/film/AGENTS.md` 由更新版本的 HyperFrames 生成，里面提到的 `/product-launch-video`、`/hyperframes-audio` 等在这个版本中**不存在**；App 显示 “Failed to load skill” 时不必处理。

**注意：** hyperframes 的 Skill 运行时可能发送一条 Skill 使用统计（Copilot 会在对话里提示，登录状态下可能关联账户）。不希望发送时，直接回复“不发送”。

**检查：** `copilot plugin list` 列出 `hyperframes`，App 的 Customize 里能看到它的 Skills。

## 步骤 1 · 把任务交给“导演”，而不是立即开工

在 App 新建本地会话。**新会话会沿用上一次的模式**，发送前先确认模式按钮显示 **Plan**、输入框边框为蓝色，模型为 **GPT-6 Luna**。输入：

```text
请先规划，不要执行。
仅修改 Lab2 和根目录的 requirements.txt。基于 Microsoft 的 Surface Laptop Ultra 官网，
用 HyperFrames CLI 制作 2 分钟、1080×1920、30fps 的竖屏产品介绍。
共 6 个镜头、每个 20 秒，加入 edge-tts 的 zh-CN-XiaoxiaoNeural 普通话女声旁白。
先给我分镜、来源核对、需要下载的素材、旁白脚本与命令行执行步骤和验收标准。
不要制作播放网页或额外界面，不要添加未经核实的价格、续航或性能数字。
规划前先调用 /hyperframes skill，确认适用的工作流，并在计划里写明会用到哪些 skill。
```

**检查：** 此时得到的是方案，不是最终视频。你应能回答“给谁看、几个镜头、使用哪些事实、最后如何验证”。

配图为实际 Plan 与 Autopilot 的 SDK 记录。步骤 3 另附后续原生验收会话的真实计划批准面板；不要把后续验收计划说成最初的分镜生成计划。

![实际计划与执行记录](screenshots/01-execution-record.png)

## 步骤 2 · 把官网当作资料，不当作模型的想象空间

打开指定 [Surface Laptop Ultra 官网](https://www.microsoft.com/en-us/surface/devices/surface-laptop-ultra) 和 [Microsoft Learn 技术规格](https://learn.microsoft.com/en-us/surface/tech-specs/surface-laptop-ultra-1stedition)。本轮复核确认正式名称为 Surface Laptop Ultra；15 英寸触控显示屏、三组 USB-C 接口及接口类型均以官方规格为据。技术规格明确不支持笔输入或 Surface Pen 兼容；维修部件与服务可用性会因市场和时间而异。

课程素材中保留了页面 URL、获取时间和哈希；产品图片直接取自该官网，**不是用生成式图像画的假产品**。图片为 Microsoft 资产，不因放进教学包就获得开源授权；对外商业发布前请另行检查使用权。

**检查：** 步骤 4 的 `python Lab2\Code\video.py prepare` 会重新读取两份官方网页，并在 `Lab2/Code/data/source.json` 记录页面哈希、抓取时间、图像来源和 SHA-256。该流程不会更新 Lab 3 的文件。

![Playwright 截取的真实产品官网](screenshots/02-official-product.png)

## 步骤 3 · 批准方案，再切换 Autopilot

检查 Plan 输出：总时长 120 秒，画面是 9:16，旁白分为 6 段与镜头对应，只使用已核实事实，不请求发布到社交平台。

在 Review plan 选择 A 后，当前 App 会直接切换 **Autopilot** 并开始执行；保持 **GPT-6 Luna**。只有未启动时才发送：

```text
批准这份计划。先调用 /hyperframes，按它给出的流程生成 2 分钟普通话女声口播稿与可编辑的 HyperFrames 分镜；产品图片用 /media-use，渲染和检查使用 /hyperframes-cli。
用 edge-tts 的 zh-CN-XiaoxiaoNeural 从文本脚本合成旁白，并通过 CLI 导出带音轨 MP4。
共 6 个 20 秒镜头。不要制作额外界面。完成后检查真实视频的尺寸、时长、帧率和音轨，
并解码实际 MP4 的镜头截图，不能用 HTML 预览截图冒充成片。
在回复里列出你实际调用了哪些 skill。
```

此前的 SDK 复现脚本会生成历史 Plan/Autopilot 记录。本轮复跑使用经过来源核对的独立文件 `Lab2/Code/data/story-2026-12-08.json` 与 `narration-2026-12-08.txt`，保留旧的执行记录，不把旧模型轨迹冒充成本轮记录。规格页关于预生产测试设备的注释不证明产品本身是预发布产品，因此脚本不使用该说法。

六个标题、旁白和事实来源已记录在带日期的复跑文件中；本轮不调用模型重写已核实的事实。

![包含镜头与真实模型记录的执行证据](screenshots/01-execution-record.png)

以下是历史实测中另外完成的**原生验收计划**：先在 Plan 检查现有视频，再批准进入 Autopilot 运行 `probe`。截图能证明原生计划审阅与批准流程，但不是最初创作分镜的历史截图。验收计划还尝试 Canvas；截图中 Canvas 的未通过状态没有被隐藏。

![真实 App 中等待批准的后续验收计划](screenshots/native-02-plan-approval.png)

![批准后的真实运行结果：视频通过，原生 Canvas 受阻](screenshots/native-03-autopilot-result.png)

## 步骤 4 · 准备渲染器和脚本

业务编排、口播稿和 edge-tts 都由 Python 命令行驱动；HyperFrames 负责渲染。先安装 Python 依赖（包含固定版本 edge-tts），再安装官方渲染器依赖：

```powershell
python -c "import sys; print(sys.executable)"  # 确认指向已激活的虚拟环境
python -m pip install -r requirements.txt --index-url https://pypi.org/simple/
npm ci --prefix Lab2\Code --ignore-scripts --no-audit --no-fund --registry=https://registry.npmjs.org/
python Lab2\Code\video.py prepare
python Lab2\Code\video.py voice
```

本轮采用经过人工核对并留档的 `data/story-2026-12-08.json` 与 `data/narration-2026-12-08.txt`，不重新调用模型改写事实。`prepare` 重新获取两份微软官方网页与官方产品图，记录页面和图像的 SHA-256，复制固定版本 GSAP，并把标题、图片路径写入镜头。章节模板按镜头生成独立组合。`voice` 通过 edge-tts 使用 `zh-CN-XiaoxiaoNeural`（普通话女声“晓晓”），生成 MP3 和 SRT；本轮脚本固定在 110–120 秒范围。

等价的 edge-tts 命令为：

```powershell
python -m edge_tts --file Lab2\Code\data\narration-2026-12-08.txt --voice zh-CN-XiaoxiaoNeural --rate=-5% `
  --write-media Lab2\Code\film\assets\narration-2026-12-08.mp3 `
  --write-subtitles Lab2\Code\film\assets\narration-2026-12-08.srt
```

脚本位置：

```text
Lab2/Code/film/index.html
Lab2/Code/film/compositions/opening.html
Lab2/Code/film/compositions/chapter.html（模板）
Lab2/Code/film/compositions/chapter-ai.html（prepare 生成）
Lab2/Code/film/compositions/chapter-workflow.html（prepare 生成）
Lab2/Code/film/compositions/chapter-repair.html（prepare 生成）
Lab2/Code/film/compositions/display.html
Lab2/Code/film/compositions/connections.html
```

**检查：** 根脚本是 `1080×1920`、总时长 120；六个镜头起点为 0、20、40、60、80、100 秒，各自独立。旁白脚本分为六段，每段与对应镜头匹配。不要用普通网页 `setTimeout` 或随机动画代替可逐帧定位的动画。

下图是这套脚本导出的**真实第一镜头成片**，不是另做的产品网页：

![实际 MP4 第一镜头](screenshots/04-video-opening.png)

## 步骤 5 · 直接运行 HyperFrames CLI

在终端依次执行：

```bash
Set-Location Lab2\Code\film
npx --no-install hyperframes browser ensure
npx --no-install hyperframes check --json
npx --no-install hyperframes render --quality delivery --fps 30 --output output/surface-ultra-2026-12-08.mp4
Set-Location ..\..\..
```

**检查：** `check` 返回 `"ok": true`，不能把 `browserSkipped:true` 或只跑了静态检查当作完整通过；`render` 显示完成并产生非空 MP4。视频应包含中文女声旁白。任何命令报错就先修复，不跳到下一步。

不需要搭建播放页面。直接用系统播放器打开：

```text
Lab2/Code/film/output/surface-ultra-2026-12-08.mp4
```

![从实际 MP4 解码的第二镜头：本地 AI 与 3D 图形](screenshots/05-video-ai.png)

## 步骤 6 · 验收的是视频文件，不是漂亮预览

回到课程根目录：

```bash
python Lab2\Code\video.py probe
```

该命令调用 `ffprobe`，把结果保存到 `film/output/ffprobe-2026-12-08.json`。通过条件是：

| 项目 | 要求 |
|---|---|
| 视频编码 | H.264 |
| 宽 × 高 | 1080 × 1920，竖屏 9:16 |
| 帧率 | 30/1 |
| 时长 | 120.000 秒，容差 0.1 秒 |
| 帧数 | 3600 |
| 声音 | 有 edge-tts 普通话女声旁白，时长 110–120 秒 |

再在播放器分别查看 10、30、50、70、90、110 秒，并听取旁白。确认有文字、产品图、中文字体、六个主题和清晰中文女声；只有“文件存在”或“尺寸正确”还不够。

本课程截图由 FFmpeg **解码最终 MP4**，不使用 HTML 预览截图冒充成片。用 `ffmpeg -v error -i Lab2/Code/film/output/surface-ultra-2026-12-08.mp4 -f null -` 检查完整视频的 3600 帧均可解码。

![实际 MP4 第三镜头：15 英寸触控屏](screenshots/06-video-display.png)

![实际 MP4 第四镜头：触控创作](screenshots/07-video-workflow.png)

![实际 MP4 第五镜头：接口信息](screenshots/08-video-ports.png)

![实际 MP4 第六镜头：维修指引与可升级存储](screenshots/09-video-repair.png)

## 排错与交付

中文方块：检查 `film/assets/NotoSansSC.ttf` 与 `@font-face`，不要只依赖讲师电脑的系统字体。画面开头为空：先跳到 1.5 秒再判断，因为入场动画从透明开始。整个镜头为空：检查 composition ID、timeline key 和镜头时长是否一致。

**最终交付：** `film/` 下的可编辑脚本、素材来源、`assets/narration-2026-12-08.mp3`、`assets/narration-2026-12-08.srt`、`output/surface-ultra-2026-12-08.mp4`、`ffprobe-2026-12-08.json` 和真实成片截图。分镜、核实过的事实及口播保存在带日期的 `data/` 文件中，不需要额外搭建任何界面。

## 2026-12-08 最终验收

实际交付 `Code/film/output/surface-ultra-2026-12-08.mp4`：H.264/AAC、1080×1920、30/1 fps、3600 帧、120.000 秒。项目 `probe` 与 `ffprobe` 均通过；完整 MP4 解码无错误。晓晓旁白源 MP3 为 113.184 秒，视频音轨为 120 秒。HyperFrames 检查 `browserSkipped:false`，lint/runtime/layout/contrast 均无错误或警告，对比度 19/19 通过；motion 检查未启用。六个镜头的实际解码帧见 `Code/film/output/contact-sheet-2026-12-08.jpg`，详细记录见 `Code/film/REVIEW.md`。

本次音轨只有用户要求的普通话旁白，没有加入背景音乐或音效；未制作播放网页或额外界面。官方事实与素材来源见 `Code/film/assets/source-2026-12-08.json`。

![六个镜头的实际 MP4 解码帧](Code/film/output/contact-sheet-2026-12-08.jpg)

## 2026-11-25 历史验收

该轮源码重新渲染后，全片解码通过；音频平均 -19.8 dB、峰值 -2.2 dB。HyperFrames 检查无错误，19 项对比度检查通过（motion 检查未启用）。尺寸 1080×1920、30 fps、3600 帧、120.000 秒，H.264/AAC。旁白 111.336 秒。见 `Code/film/output/acceptance-2026-11-25.json` 的源码、素材和成片 SHA-256。未重复模型调用。
