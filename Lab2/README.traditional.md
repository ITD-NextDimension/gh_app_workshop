# Lab 2 · 產品故事：用 CLI 把官網變成直式影片

本文件使用繁體中文；課程程式、介面與教學截圖沿用原版，畫面文字可能為簡體中文，請對照實際介面操作。

[簡體中文](README.md) | [繁體中文](README.traditional.md)

**故事：** 小遊戲贏得了同事的興趣。接下來，工作室請你為 Surface Laptop Ultra 做一段適合手機觀看的產品短片。你不負責發明產品參數，而是把有來源的事實講清楚。

預計 **45 分鐘**。按照最終要求，本 Lab **只生成 HyperFrames 腳本和影片，不構建額外網頁、播放介面或產品管理介面**。Python 負責模型呼叫、資料準備與規格核驗；真正的渲染由 **HyperFrames CLI** 完成。

**目標：** `1080×1920`、`9:16`、`30fps`、`120 秒`，共 6 個各 20 秒的鏡頭；使用 `edge-tts` 的曉曉普通話女聲合成旁白，並匯出字幕檔案。模型為 GPT-6 Luna，工作方式為 **Plan → 審閱 → Autopilot**。

所有命令預設在課程根目錄執行；步驟 5 會明確進入 `film` 目錄。

## 步驟 0 · 先教會 Copilot 做影片：安裝 HyperFrames Skills

> 如果第 0 章已經執行過 `scripts/setup.sh` / `scripts\setup.ps1`（沒有加跳過參數），Skills 和 Lab 2 的 npm 依賴已經裝好，下面的命令可以只執行 `copilot plugin list` 確認。

**為什麼：** 提示詞只描述“要什麼”；Skill 是可複用的“做法說明書”，告訴 Copilot HyperFrames 的規則（時間軸註冊、`data-*` 屬性、渲染與檢查命令）。`Lab2/Code/film/AGENTS.md` 也要求先用 Skills 再改 composition。

在終端執行（macOS 與 Windows PowerShell 命令相同）：

```bash
copilot plugin marketplace add heygen-com/hyperframes
copilot plugin install hyperframes@hyperframes
copilot plugin list
```

然後在 App 開啟 **Customize**，確認能看到 `hyperframes` 的 Skills。看不到時先重啟 App；仍看不到再在 `Lab2/Code/film` 目錄執行 `npx hyperframes skills update`（專案內安裝）。

| Skill | 管什麼 | 本 Lab 是否用到 |
|---|---|---|
| `/hyperframes` | 總入口：判斷該走哪個工作流，講清 composition、時間軸和 `data-*` 規則 | 是 |
| `/hyperframes-cli` | `check`、`preview`、`render` 等命令列用法 | 是 |
| `/media-use` | 產品圖片與素材的處理方式 | 是 |
| `/hyperframes-registry` | 安裝現成的動畫塊和元件 | 可選 |
| `/figma`、`/slideshow`、`/remotion-to-hyperframes`、`/reverse-any-video`、`/style-sampling` | 其他場景 | 否 |

以上是 hyperframes 擴充功能 v0.9.96 安裝的 9 個 Skills。`Lab2/Code/film/AGENTS.md` 由更新版本的 HyperFrames 生成，裡面提到的 `/product-launch-video`、`/hyperframes-audio` 等在這個版本中**不存在**；App 顯示 “Failed to load skill” 時不必處理。

**注意：** hyperframes 的 Skill 執行時可能傳送一條 Skill 使用統計（Copilot 會在對話裡提示，登入狀態下可能關聯帳戶）。不希望傳送時，直接回復“不傳送”。

**檢查：** `copilot plugin list` 列出 `hyperframes`，App 的 Customize 裡能看到它的 Skills。

## 步驟 1 · 把任務交給“導演”，而不是立即開工

在 App 新建本地會話。**新會話會沿用上一次的模式**，傳送前先確認模式按鈕顯示 **Plan**、輸入框邊框為藍色，模型為 **GPT-6 Luna**。輸入：

```text
請先規劃，不要執行。
僅修改 Lab2 和根目錄的 requirements.txt。基於 Microsoft 的 Surface Laptop Ultra 官網，
用 HyperFrames CLI 製作 2 分鐘、1080×1920、30fps 的直式產品介紹。
共 6 個鏡頭、每個 20 秒，加入 edge-tts 的 zh-CN-XiaoxiaoNeural 普通話女聲旁白。
先給我分鏡、來源核對、需要下載的素材、旁白腳本與命令列執行步驟和驗收標準。
不要製作播放網頁或額外介面，不要新增未經核實的價格、續航或效能數字。
規劃前先呼叫 /hyperframes skill，確認適用的工作流，並在計劃裡寫明會用到哪些 skill。
```

**檢查：** 此時得到的是方案，不是最終影片。你應能回答“給誰看、幾個鏡頭、使用哪些事實、最後如何驗證”。

配圖為實際 Plan 與 Autopilot 的 SDK 記錄。步驟 3 另附後續原生驗收會話的真實計劃批准面板；不要把後續驗收計劃說成最初的分鏡生成計劃。

![實際計劃與執行記錄](screenshots/01-execution-record.png)

## 步驟 2 · 把官網當作資料，不當作模型的想像空間

開啟指定 [Surface Laptop Ultra 官網](https://www.microsoft.com/en-us/surface/devices/surface-laptop-ultra)。核對產品名稱、15 吋觸控螢幕與介面資訊。官網變化時應重新核對，不沿用舊截圖斷言最新配置。

課程素材中保留了頁面 URL、獲取時間和雜湊；產品圖片直接取自該官網，**不是用生成式影像畫的假產品**。圖片為 Microsoft 資產，不因放進教學包就獲得開源授權；對外商業釋出前請另行檢查使用權。

**檢查：** `Lab2/Code/data/source.json` 和 `facts.json` 存在；步驟 4 的來源準備只更新 Lab 2，不碰 Lab 3。

![Playwright 擷取的真實產品官網](screenshots/02-official-product.png)

## 步驟 3 · 批准方案，再切換 Autopilot

檢查 Plan 輸出：總時長 120 秒，畫面是 9:16，旁白分為 6 段與鏡頭對應，只使用已核實事實，不請求釋出到社交平臺。

在 App 批准方案並切換 **Autopilot**，仍保持 **GPT-6 Luna**，傳送：

```text
批准這份計劃。先呼叫 /hyperframes，按它給出的流程生成 2 分鐘普通話女聲口播稿與可編輯的 HyperFrames 分鏡；產品圖片用 /media-use，渲染和檢查使用 /hyperframes-cli。
用 edge-tts 的 zh-CN-XiaoxiaoNeural 從文字腳本合成旁白，並通過 CLI 匯出帶音軌 MP4。
共 6 個 20 秒鏡頭。不要製作額外介面。完成後檢查真實影片的尺寸、時長、幀率和音軌，
並解碼實際 MP4 的鏡頭截圖，不能用 HTML 預覽截圖冒充成片。
在回覆裡列出你實際呼叫了哪些 skill。
```

參考實現的等價 Python SDK 復現命令：

```bash
python Lab2/Code/story.py
```

這會儲存真實 Plan 與 Autopilot 輸出到 `Code/data/story.json`。腳本中的自動批准只針對本課程公開資料；課堂 App 操作應由學員先審閱計劃，不能把自動批准誤認為真人已經點擊批准。

**檢查：** `plan_trace.mode` 為 `plan`，`trace.mode` 為 `autopilot`，兩者的 `model` 都是 `gpt-6-luna`。六個標題寫入鏡頭變數；六段口播稿寫入 `data/narration.txt`，隨後由 edge-tts 命令列合成音訊。

![包含鏡頭與真實模型記錄的執行證據](screenshots/01-execution-record.png)

以下是本次製作中另外完成的**原生驗收計劃**：先在 Plan 檢查現有影片，再批准進入 Autopilot 執行 `probe`。截圖能證明原生計劃審閱與批准流程，但不是最初創作分鏡的歷史截圖。驗收計劃還嘗試 Canvas；截圖中 Canvas 的未通過狀態沒有被隱藏。

![真實 App 中等待批准的後續驗收計劃](screenshots/native-02-plan-approval.png)

![批准後的真實執行結果：影片通過，原生 Canvas 受阻](screenshots/native-03-autopilot-result.png)

## 步驟 4 · 準備渲染器和腳本

業務編排、口播稿和 edge-tts 都由 Python 命令列驅動；HyperFrames 負責渲染。先安裝 Python 依賴（包含固定版本 edge-tts），再安裝官方渲染器依賴：

```powershell
python -c "import sys; print(sys.executable)"  # 確認指向已啟動的虛擬環境
python -m pip install -r requirements.txt --index-url https://pypi.org/simple/
npm ci --prefix Lab2\Code --ignore-scripts --no-audit --no-fund --registry=https://registry.npmjs.org/
python Lab2\Code\video.py prepare
python Lab2\Code\video.py voice
```

本輪採用已核對的 `data/story-2026-12-08.json` 與 `data/narration-2026-12-08.txt`，不重新呼叫模型改寫事實。`prepare` 下載官網產品圖、帶授權檔案的 Noto Sans SC 字型，複製固定版本 GSAP，並把標題寫入鏡頭。章節模板會按每個鏡頭生成獨立、已填入正文的組合，避免複用元件時章節內容互相覆蓋。`voice` 通過 edge-tts 命令列使用 `zh-CN-XiaoxiaoNeural`（普通話女聲“曉曉”），生成 MP3 和 SRT。

等價的 edge-tts 命令為：

```powershell
python -m edge_tts --file Lab2\Code\data\narration-2026-12-08.txt --voice zh-CN-XiaoxiaoNeural --rate=-5% `
  --write-media Lab2\Code\film\assets\narration-2026-12-08.mp3 `
  --write-subtitles Lab2\Code\film\assets\narration-2026-12-08.srt
```

腳本位置：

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

**檢查：** 根腳本是 `1080×1920`、總時長 120；六個鏡頭起點為 0、20、40、60、80、100 秒，各自獨立。旁白腳本分為六段，每段與對應鏡頭匹配。不要用普通網頁 `setTimeout` 或隨機動畫代替可逐幀定位的動畫。

下圖是這套腳本匯出的**真實第一鏡頭成片**，不是另做的產品網頁：

![實際 MP4 第一鏡頭](screenshots/04-video-opening.png)

## 步驟 5 · 直接執行 HyperFrames CLI

在終端依次執行：

```powershell
Set-Location Lab2\Code\film
npx --no-install hyperframes browser ensure
npx --no-install hyperframes check --json
npx --no-install hyperframes render --quality delivery --fps 30 --output output/surface-ultra-2026-12-08.mp4
Set-Location ..\..\..
```

**檢查：** `check` 返回 `"ok": true`，不能把 `browserSkipped:true` 或只跑了靜態檢查當作完整通過；`render` 顯示完成並產生非空 MP4。影片應包含中文女聲旁白。任何命令報錯就先修復，不跳到下一步。

不需要搭建播放頁面。直接用系統播放器開啟：

```text
Lab2/Code/film/output/surface-ultra-2026-12-08.mp4
```

![從實際 MP4 解碼的第二鏡頭：本地 AI 與 3D 圖形](screenshots/05-video-ai.png)

## 步驟 6 · 驗收的是影片檔案，不是漂亮預覽

回到課程根目錄：

```bash
python Lab2/Code/video.py probe
```

該命令呼叫 `ffprobe`，把結果儲存到 `film/output/ffprobe-2026-12-08.json`。通過條件是：

| 專案 | 要求 |
|---|---|
| 影片編碼 | H.264 |
| 寬 × 高 | 1080 × 1920，直式 9:16 |
| 幀率 | 30/1 |
| 時長 | 120.000 秒，容差 0.1 秒 |
| 幀數 | 3600 |
| 聲音 | 有 edge-tts 普通話女聲旁白，時長 110–120 秒 |

再在播放器分別檢視 10、30、50、70、90、110 秒，並聽取旁白。確認有文字、產品圖、中文字型、六個主題和清晰中文女聲；只有“檔案存在”或“尺寸正確”還不夠。

本課程截圖由 FFmpeg **解碼最終 MP4**，不使用 HTML 預覽截圖冒充成片。用 `ffmpeg -v error -i Lab2\Code\film\output\surface-ultra-2026-12-08.mp4 -f null -` 檢查完整影片的 3600 幀均可解碼。

![實際 MP4 第三鏡頭：15 吋觸控螢幕](screenshots/06-video-display.png)

![實際 MP4 第四鏡頭：觸控創作](screenshots/07-video-workflow.png)

![實際 MP4 第五鏡頭：介面資訊](screenshots/08-video-ports.png)

![實際 MP4 第六鏡頭：維修指引與可升級儲存](screenshots/09-video-repair.png)

## 排錯與交付

中文方塊：檢查 `film/assets/NotoSansSC.ttf` 與 `@font-face`，不要只依賴講師電腦的系統字型。畫面開頭為空：先跳到 1.5 秒再判斷，因為入場動畫從透明開始。整個鏡頭為空：檢查 composition ID、timeline key 和鏡頭時長是否一致。

**最終交付：** `film/` 下的可編輯腳本、素材來源、`assets/narration-2026-12-08.mp3`、`assets/narration-2026-12-08.srt`、`output/surface-ultra-2026-12-08.mp4`、`ffprobe-2026-12-08.json` 和真實成片截圖。`data/story-2026-12-08.json` 儲存已核對分鏡，`data/narration-2026-12-08.txt` 儲存合成腳本，不需要額外搭建任何介面。

## 2026-12-08 實際成片驗收

實際交付 `Code/film/output/surface-ultra-2026-12-08.mp4`：H.264/AAC、1080×1920、30/1 fps、3600 幀、120.000 秒。專案 `probe` 與 `ffprobe` 均通過；完整 MP4 解碼無錯誤。曉曉旁白源 MP3 為 113.184 秒，影片音軌為 120 秒。HyperFrames 檢查 `browserSkipped:false`，lint/runtime/layout/contrast 均無錯誤或警告，對比度 19/19 通過；motion 檢查未啟用。六個鏡頭的實際解碼影格見 `Code/film/output/contact-sheet-2026-12-08.jpg`，詳細紀錄見 `Code/film/REVIEW.md`。

本次音軌只有要求的普通話旁白，沒有加入背景音樂或音效；未製作播放網頁或額外介面。官方事實與素材來源見 `Code/film/assets/source-2026-12-08.json`。

![六個鏡頭的實際 MP4 解碼影格](Code/film/output/contact-sheet-2026-12-08.jpg)
