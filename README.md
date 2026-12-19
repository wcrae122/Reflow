# Reflow｜被打斷，也能 90 秒回神

> 把注意力放回你手上。  
> iOS · SwiftUI · SwiftData · TipKit · Swift Charts · Gemini（內建）

Reflow 是一款「專注中被打斷之後，帶你回來」的注意力管理 App。介面走**極簡紙張風格**：暖白紙底、深墨文字、細描邊平面卡片與低飽和藍色重點，並完整支援淺色／深色模式。

它結合兩個核心：

- **Resume／回神**：開始專注前先寫一張「回歸卡」（我做到哪／下一步是什麼）。被打斷時，不用自責，選一個原因，再用 90 秒的回神流程把自己帶回剛才的位置。
- **Attention Ledger／注意力帳本**：把深度專注、回神、休息、散步、運動、睡眠，以及短影音、熬夜、多工切換等「注意力支出」都記成點數。每週用一段話整理你的節奏，並提出下週可以試的一個小實驗。

**Gemini API Key 已內建在 App 裡，第一次開啟就直接是 Gemini 模式**，使用者不需要手動輸入；若網路或額度異常，四項 AI 功能都會自動退回離線規則。所有紀錄都留在這台裝置上。

---

## 目錄

- [截圖](#截圖)
- [四個分頁](#四個分頁)
- [核心流程](#核心流程)
- [功能列表](#功能列表)
- [注意力點數規則](#注意力點數規則)
- [AI 功能（內建 Gemini）](#ai-功能內建-gemini)
- [多語系](#多語系)
- [技術架構](#技術架構)
- [執行方式](#執行方式)
- [啟動參數（開發測試用）](#啟動參數開發測試用)
- [專案結構](#專案結構)
- [已知限制與後續規劃](#已知限制與後續規劃)
- [免責聲明](#免責聲明)

---

## 截圖

| 登入 | 專注首頁 | 深色專注首頁 |
| --- | --- | --- |
| ![登入](Screenshots/01-login.png) | ![專注](Screenshots/02-focus.png) | ![深色專注](Screenshots/03-focus-dark.png) |

| 任務 | 統計總覽 | 專注時間圖表 |
| --- | --- | --- |
| ![任務](Screenshots/04-tasks.png) | ![統計總覽](Screenshots/05-stats-overview.png) | ![圖表](Screenshots/06-stats-charts.png) |

| 專注熱度 | 注意力帳本 | 一句話記帳 |
| --- | --- | --- |
| ![熱度](Screenshots/07-stats-heatmap.png) | ![帳本](Screenshots/08-ledger.png) | ![一句話記帳](Screenshots/09-quick-add-gemini.png) |

開始專注三步驟（步驟一／Gemini 回歸卡）：

| 步驟一 | 回歸卡 · Gemini |
| --- | --- |
| ![步驟一](Screenshots/10-start-step1.png) | ![回歸卡](Screenshots/11-return-card-gemini.png) |

專注中與回神（皆為實際呼叫 Gemini 的畫面）：

| 專注中 | 中斷原因 | 90 秒回神 · Gemini 小語 |
| --- | --- | --- |
| ![專注中](Screenshots/12-active-session.png) | ![中斷原因](Screenshots/13-interrupt-reason.png) | ![回神](Screenshots/14-reentry-gemini.png) |

| 每週帳單 · Gemini＋中斷原因 | 休息計時 | 專注完成 |
| --- | --- | --- |
| ![每週帳單](Screenshots/15-weekly-report-gemini.png) | ![休息](Screenshots/17-break-short.png) | ![完成](Screenshots/22-completion.png) |

| 設定 · 說明 · AI 已啟用 | 設定 · 資料與關於 | 深色設定 |
| --- | --- | --- |
| ![設定說明](Screenshots/18-settings-ai.png) | ![關於](Screenshots/19-settings-about.png) | ![深色設定](Screenshots/20-settings-dark.png) |

| 深色統計 |
| --- |
| ![深色統計](Screenshots/21-stats-dark.png) |

英文介面（介面與離線 AI 回覆會跟著語言切換）：

| English · Focus | English · Tasks | English · Stats |
| --- | --- | --- |
| ![English Focus](Screenshots/23-english-focus.png) | ![English Tasks](Screenshots/24-english-tasks.png) | ![English Stats](Screenshots/25-english-stats.png) |

| English · Ledger | English · Settings | English · Return card · Gemini |
| --- | --- | --- |
| ![English Ledger](Screenshots/26-english-ledger.png) | ![English Settings](Screenshots/27-english-settings.png) | ![English Return card](Screenshots/28-english-return-card.png) |

| English · Charts | English · 離線規則記帳 | English · Help |
| --- | --- | --- |
| ![English Charts](Screenshots/29-english-stats-charts.png) | ![English Offline](Screenshots/30-english-offline-quickadd.png) | ![English Help](Screenshots/31-settings-help-en.png) |

`Screenshots/` 共 30 張；完整尺寸與其餘截圖可直接開啟資料夾。部分截圖中的任務、專注與帳本內容為開發期間的測試資料；App 本身不內建帳號或預載資料，第一次開啟是空的。

---

## 四個分頁

| 分頁 | 定位 |
| --- | --- |
| **專注** | 首頁就是計時器：中央大字倒數、上方一行「目前任務＋今日分鐘」、下方一顆高對比主要按鈕。 |
| **任務** | 今天真的做得到的 1–3 件事；選為「目前任務」後可在開始專注時綁定，完成後累積專注分鐘。 |
| **統計** | 上方「總覽」看今日、圖表、熱度、AI 週帳單與中斷原因；下方「帳本」記一筆並回顧每天收支。 |
| **設定** | 分組列表：專注節奏、外觀、通知、資料、關於與說明；AI 狀態與規則說明收在「說明」頁。 |

---

## 核心流程

1. **登入**：App 每次重新開啟都會回到登入頁；第一次使用請先建立帳號，之後用 Email 與密碼登入。App 不內建任何帳號或預載資料。
2. **選目前任務**：在「任務」頁新增今天的事、點一下設為目前任務；「專注」頁上方那行也能快速切換或選「不指定任務」。
3. **開始前**：按「開始專注」開啟三步驟 Sheet：
   - 選擇要綁定的任務與時長（15／25／45／60／90 分鐘）；
   - 寫 **回歸卡**：`我做到哪` + `下一步是什麼`，可手動填，或把雜亂進度貼上按「Gemini 幫我整理」；
   - 確認後開始。
4. **專注中**：全螢幕專注畫布只留下倒數、綁定任務、回歸卡與「我被打斷了」。時間以時間戳計算；本機通知提醒時間到；離開前景再回來會詢問是否記為中斷。
5. **被打斷了**：選最接近的原因（通知跳出／電話／有人找我／自己滑走／其他），需要時補一句備註。
6. **90 秒回神**：
   - 看一眼回歸卡；
   - 4-7-8 呼吸圓圈（吸 4 秒、停 7 秒、吐 8 秒），倒數 90 秒；
   - 只挑一件最小下一步（例如「先寫方法章節那一小段」「先做 5 分鐘就好」「只打開檔案，不要求進度」）；
   - Gemini（或離線規則）給一句「回神小語」。
7. **我回來了**：自動寫入兩筆帳本——中斷損失與成功回神 +15 點，播放彩帶，回到專注畫面。也可中途「先停一下」直接回專注，或放棄這次專注。
8. **完成**：完成專注後，依實際深度專注分鐘數每分鐘 +1 點（未滿 1 分鐘不計），同一次完成會把分鐘數累積到綁定任務；完成畫面顯示「+N 點已存入注意力帳本」與「也累積到某任務」。
9. **休息**：首頁切到「短休息」（預設 5 分鐘）或「長休息」（預設 15 分鐘），畫面換成薄荷綠休息畫布；休息不計點，時間到用通知提醒，跳過前會再確認。每完成 N 次專注（預設 4 次）首頁會建議長休息。
10. **回顧**：在「統計 → 總覽」看今日／本週、7 天／4 週／6 個月／1 年專注長條圖、近 12 週熱度圖、每週帳單與中斷原因；在「統計 → 帳本」記一筆或篩選、刪除紀錄。

---

## 功能列表

### 登入與帳號
- 電子郵件 + 密碼註冊／登入；密碼以鹽值 + SHA-256 雜湊儲存（`CryptoKit`），不存明文。
- 每次重新開啟 App 都會回到登入畫面（登入狀態只保留在記憶體），帳號與紀錄仍保存在裝置上。
- 電子郵件唯一性、密碼長度與格式驗證、錯誤提示。

### 專注（首頁）
- 大字倒數計時器，採「時間戳」而非前景 Timer 累加；切到背景或中斷期間都不會多算。
- 專注／短休息／長休息三段切換（分段或左右滑動），每種狀態有不同底色與文字層次（專注畫布、薄荷綠休息畫布）。
- 時長可調：專注 15／25／45／60／90 分鐘、短休息 3／5／10 分鐘、長休息 10／15／20／30 分鐘；預設值在設定頁調整。
- 上方一行顯示目前任務與今日已專注分鐘；底部只有一顆高對比主要按鈕，放在拇指區。
- 最近專注列表：顯示每次的分鐘數、中斷次數、成功回神次數與平均回神秒數。
- 迴圈設定：每完成 N 次專注建議「長休息」。

### 開始專注與進行中
- 三步驟 Sheet：任務與時長 → 回歸卡（Gemini 整理）→ 開始。
- 全螢幕專注：倒數、綁定任務、回歸卡、已中斷次數；離開前景偵測（`scenePhase`）回來後詢問是否記為中斷。
- 本機通知（`UNUserNotificationCenter`）提醒專注或休息結束。
- 放棄專注需二次確認；完成時用 **ConfettiSwiftUI** 播彩帶。
- 完成時寫入深度專注點數、把分鐘數累積到綁定任務；未滿 1 分鐘或放棄則不計點。

### 任務
- 今日任務清單：新增、完成（打勾）、復原、長按刪除、設定為目前任務。
- 每張任務卡顯示已累積的專注分鐘；標示「目前任務」。
- 可按 ▶ 直接開始該任務的專注（走三步驟 Sheet）。
- 空狀態提示「一次只列今天真的做得到的 1–3 件事」。

### 90 秒回神
- 中斷原因選擇、備註、回神小語（Gemini／離線規則）。
- 90 秒回合倒數環、4-7-8 呼吸動畫、最小下一步選擇。
- 完成回神自動寫入帳本（中斷損失 + 回神 +15 點）；放棄回神仍保留中斷損失。
- 可中途「先停一下」直接回到專注，或「放棄這次專注」。

### 注意力帳本
- 今日結餘、今日存入／支出與筆數。
- 全部／存入／支出篩選；依日期分組的紀錄列表；長按可刪除單筆。
- 快速記一筆（Quick Add）：
  - **一句話記帳**：輸入一句話，自動判斷存入或支出、分類、分鐘數與清理後的備註（支援 Gemini 與離線規則），結果可再手動微調分類、分鐘與備註。
  - **手動選分類**：從 13 種分類中挑選，調整分鐘數與備註。

### 統計
- 上方分段：**總覽**／**帳本**。
- 總覽摘要卡：今日專注分鐘、連續天數、本週專注、本週完成段數、今日完成段數。
- 專注時間長條圖（Swift Charts）：7 天／4 週／6 個月／1 年四段切換，今日或本週以深色標示；空狀態與無障礙標籤。
- 專注熱度圖：近 12 週、每格一天，顏色越深代表專注越久。
- 每週注意力帳單：Gemini 或離線規則、可重新產生、保存於裝置、展開看上一週。
- 中斷原因：近 7 天次數、最常見原因與百分比，依次數排序的橫向長條。
- 空／載入（正在整理…）／錯誤退回離線／成功狀態皆有處理。

### 設定
- 主畫面只留下真正需要操作的項目，不放長篇說明。
- 個人檔案卡：頭像字首、顯示名稱、電子郵件、已記筆數與累積專注分鐘數。
- 專注節奏：預設專注時間、短休息、長休息、循環次數（步進器）。
- 外觀：跟隨系統／淺色／深色（`@AppStorage` 驅動整個 App）。
- 本機通知、語言：精簡列＋「通知設定」／「系統設定」按鈕，直接跳到系統設定。
- 資料：清除我的資料；清除前以確認對話框說明影響範圍（任務、專注、中斷、帳本與帳單，帳號保留）。
- 關於 Reflow：版本、**說明**（開啟 `HelpSheet`）。
- 登出。

### 說明（設定 → 關於 Reflow → 說明）
- **AI 功能**：Gemini 已啟用／離線模式狀態、內建模型與免設定 Key 說明、四項 AI 功能清單、Key 與資料傳送範圍、離線備援說明。
- **資料與隱私**：紀錄只存本機、無雲端同步、每次開啟回到登入頁、清除資料的範圍與不可復原。
- **注意力點數**：深度專注、成功回神、中斷損失、手動記帳與休息的規則。
- **免責聲明**：非醫療或心理治療服務；持續困擾請尋求專業協助。
- AI 狀態、資料用途與規則說明都集中在這裡，不再佔用設定主畫面。

### TipKit
- `ReturnCardTip`：第一次使用時提示先寫回歸卡；完成第一段專注後失效。
- `QuickAddTip`：帳本沒有任何紀錄時提示一句話記帳；完成第一筆後失效。
- `WeeklyReportTip`：有已完成專注但尚未產生本週帳單時提示；產生後失效。
- 三個提示由共用的 `@Parameter`（`ReflowTips`）驅動。

---

## 注意力點數規則

| 行為 | 點數 |
| --- | --- |
| 深度專注（實際專注分鐘，中斷期間不計） | 每分鐘 **+1 點** |
| 完成 90 秒回神 | 每次 **+15 點** |
| 中斷損失 | 每 30 秒 **−1 點**（最少 **−2 點**），無條件進位 |
| 手動記帳（任何分類） | 每分鐘 **1 點**，最少 **1 點**；存入分類為正、支出分類為負 |
| 休息 | 不計點，但時間到以通知提醒 |
| 放棄專注 | 不獲得專注點數；已發生的中斷仍記為支出 |

- 未滿 1 分鐘的專注不計點。
- 連續中斷時，中斷損失只在回神完成或結束專注時寫入，避免重複計算。
- 點數是 Reflow 自訂的「注意力比喻」，用來觀察節奏，**不是臨床或醫療指標**。

---

## AI 功能（內建 Gemini）

**Gemini API Key 不會存放在原始碼或 Git 中**：`Reflow/Services/BuiltInConfig.swift` 會在啟動時讀取本機的 `Reflow/Services/Secrets.plist`（已列入 `.gitignore`）。在本機填入 Key 後 build，Key 會被打包進 App，第一次開啟就是 Gemini 模式，使用者不需要手動輸入，設定頁也不會出現 Key 輸入框；若沒有這個檔案或字串為空，App 會自動走離線規則，功能仍可完整使用。

| 功能 | Gemini 模式 | 離線規則（備援） |
| --- | --- | --- |
| 回歸卡整理 | 把雜亂進度濃縮成「我做到哪／下一步」兩句 | 抓取第一句為「我做到哪」、其餘為「下一步」，太短時給預設提示 |
| 一句話記帳 | 判斷存入／支出、分類、分鐘數、清理後的備註 | 關鍵字比對分類（例如 IG／短影音→短影音、散步→散步、午睡→睡眠），解析分鐘數 |
| 回神小語 | 依回歸卡與中斷原因給一句溫和提醒 | 依中斷原因挑選對應的溫和提醒 |
| 每週帳單 | 用一段話總結專注、中斷時段與支出，提議下週一個小實驗 | 以當週統計套用固定句型 |

- 模型：`gemini-2.5-flash`（Google Generative Language REST API）。
- 觸發方式：只有使用者按下 AI 功能（Gemini 幫我整理／記一筆／開始回神／產生帳單）時，才會把必要文字或匿名統計送到 Gemini；其餘時間全離線運作。
- 遇到 429／5xx（模型忙碌）會自動等待並重試，最多三次（0.7 秒、1.5 秒）；仍失敗、逾時或額度用完時退回離線規則，並在介面標示「離線規則」。
- 英文介面下，四項離線規則與離線回覆也會以英文輸出，AI 提示也要求以英文回答。
- 設定／換 Key：編輯本機的 `Reflow/Services/Secrets.plist`，把 `GEMINI_API_KEY` 填成新的 Key 字串（`AIza...` 或新版 `AQ...` 格式）後重新 build；此檔已被 `.gitignore` 排除，不會被 commit 或上傳。格式範例見 `BuiltInConfig.swift` 的註解。
- **安全提醒**：編譯進 App 的 Key 仍可從用戶端取出，這是「免設定即可用」示範的取捨。請使用專門為此專案申請的 Key，在 Google Cloud 限制只允許 Generative Language API，Demo／評分後就撤換；正式上架應改由自己的後端 proxy 代呼叫。**請勿把 Key 寫進任何會被 Git 追蹤的檔案**。沒有 Key 時 App 仍完整可用。

---

## 多語系

- 開發語言：`zh-Hant`（繁體中文）；支援 `en`（English）。
- 使用 **String Catalog**：`Reflow/Localizable.xcstrings`，共 499 條字串，皆附英文翻譯。
- 介面跟隨系統語言；日期、數字與相對時間交給系統格式器。
- 介面、離線 AI 回覆與日期格式都會依系統語言切換；使用者自己輸入的內容與已產生的帳單文字不會被翻譯。

---

## 技術架構

| 技術 | 用途 |
| --- | --- |
| SwiftUI（iOS 18+） | 全部介面；`NavigationStack`、`ScrollViewReader`、`sheet`、`fullScreenCover`、`confirmationDialog`、`Canvas` 呼吸圈 |
| SwiftData | `AppUser`、`FocusTask`、`FocusSession`、`Interruption`、`LedgerEntry`、`WeeklyReport`；`@Query`、`#Predicate`、關聯 |
| TipKit | 三個情境提示與共用 `@Parameter` |
| Swift Charts | 專注時間長條圖（7 天／4 週／6 個月／1 年） |
| ConfettiSwiftUI 3.0.0（SPM） | 完成專注／完成回神時的彩帶動畫 |
| CryptoKit | 密碼鹽值 + SHA-256 雜湊 |
| UserNotifications | 專注與休息時間到的本機通知 |
| Observation（`@Observable`） | `AuthService`、`AIService` 狀態管理 |
| Dynamic light/dark | `Palette` 依系統或使用者選擇切換暖白紙底／深墨夜底 |

### 資料模型

- **AppUser**：`email`（unique）、`displayName`、`salt`、`passwordHash`、`createdAt`。
- **FocusTask**：`id`、`ownerEmail`、`title`、`createdAt`、`isDone`、`doneAt`、`focusedMinutes`。
- **FocusSession**：`id`、`ownerEmail`、`goal`、`plannedMinutes`、`startedAt`、`endedAt`、`status`（`active`／`completed`／`endedEarly`）、`returnCardWhere`、`returnCardNext`、`focusMinutes`、`interruptedCount`、`recoveredCount`、`taskID`、`interruptions`。`focusedSeconds(at:)` 會扣掉尚未結束的中斷時間與已完成中斷的長度。
- **Interruption**：`reason`、`note`、`startedAt`、`resumedAt`、`recoverySeconds`、`completedReentry`、`returnCardSnapshot`。
- **LedgerEntry**：`ownerEmail`、`kind`（`deposit`／`withdrawal`）、`category`、`points`、`minutes`、`note`、`timestamp`、`source`（`session`／`recovery`／`manual`／`parsed`）。
- **WeeklyReport**：`ownerEmail`、`weekStart`、`generatedAt`、`text`、`isOffline`、`focusMinutes`、`interruptionCount`、`avgRecoverySeconds`。

### 邏輯層
- `AttentionEngine.swift`：`AttentionRules`（點數公式）、`StatsBuilder`（週統計、每日結餘、連續天數、專注長條圖分桶、近 12 週熱度）。
- `AIService.swift`：Gemini REST 呼叫、JSON 解析、四項功能的離線 fallback。
- `BuiltInConfig.swift`：模型名稱與本機 `Secrets.plist` 的 Gemini Key 讀取（Key 不進 Git）。
- `AuthService.swift`：註冊、登入、登出。
- `FocusNotifications.swift`：專注與休息通知排程／取消。

---

## 執行方式

需求：Xcode 26 以上（本專案以 Xcode 27 / iOS 27 模擬器驗證）、iOS 18.0+ 的 iPhone 模擬器或實機。

```bash
cd Reflow
open Reflow.xcodeproj
```

1. 選擇 `Reflow` scheme 與任一 iPhone 模擬器，按 ⌘R。
2. 第一次開啟 SPM 套件（ConfettiSwiftUI）會自動解析。
3. Gemini Key 已內建，不需任何設定；若 Key 失效或未填，App 會自動走離線規則。
4. 實機執行時請在 Xcode 的 Signing & Capabilities 選擇自己的 Team，並把 Bundle Identifier `com.example.Reflow` 改成自己的識別碼。

命令列編譯（不需簽章）：

```bash
xcodebuild -project Reflow.xcodeproj -scheme Reflow \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO build
```

> 專案已關閉 `ENABLE_DEBUG_DYLIB`，避免在部分 Xcode / 模擬器組合下出現白畫面。

---

## 啟動參數（開發測試用）

App **不內建示範帳號，也不預載任何示範資料**；第一次開啟時資料庫是空的，請先建立自己的帳號（密碼以鹽值 + SHA-256 雜湊儲存）。

為了方便截圖與驗證，App 支援以下開發測試用的啟動參數（`launch arguments`）：

| 參數 | 作用 |
| --- | --- |
| `-signout` | 啟動時回到登入頁 |
| `-tab focus\|tasks\|stats\|settings` | 啟動時切換分頁 |
| `-statsSection overview\|ledger` | 統計頁開啟「總覽」或「帳本」 |
| `-scrollTo <anchor>` | 自動捲動：統計頁 `summary`／`chart`／`heatmap`／`report`／`reasons`；設定頁 `rhythm`／`appearance`／`about`。設定頁傳 `ai`／`data`／`help` 會直接開啟「說明」Sheet |
| `-appearance system\|light\|dark` | 啟動時指定外觀 |
| `-autoInterrupt notification\|phoneCall\|someone\|selfScroll\|other\|picker` | 在進行中的專注自動觸發中斷原因與 90 秒回神；`picker` 只停在原因選擇 |
| `-autoOpenStart 1` | 在專注頁自動開啟「開始專注」Sheet（步驟一） |
| `-autoDraftCard 1` | 自動填入範例進度並請 Gemini（或離線規則）整理回歸卡 |
| `-autoBreak short\|long` | 直接開始短／長休息計時 |
| `-autoQuickAdd 1` | 在帳本頁自動開啟「一句話記帳」並解析範例句子 |
| `-autoReport 1` | 在統計頁自動產生本週帳單 |
| `-noNotify` | 不排程本機通知（方便重複截圖） |
| `-forceOfflineAI` | 強制使用離線規則、不呼叫 Gemini |
| `-AppleLanguages '(en)' -AppleLocale en_US` | 以英文啟動 |

例如：

```bash
xcrun simctl launch booted com.example.Reflow -tab stats -statsSection overview -autoReport 1 -scrollTo report
```

---

## 專案結構

```
Reflow/
├── Reflow.xcodeproj
├── Reflow/
│   ├── ReflowApp.swift                 # App 入口、ModelContainer、外觀與環境注入
│   ├── Localizable.xcstrings           # String Catalog（zh-Hant → en，499 條）
│   ├── App/
│   │   ├── RootView.swift              # 登入／主介面切換
│   │   └── MainTabView.swift           # 四個分頁：專注／任務／統計／設定
│   ├── Models/
│   │   └── AttentionModels.swift       # SwiftData 模型與 enum
│   ├── Services/
│   │   ├── AttentionEngine.swift       # 點數規則、統計、熱度與分桶
│   │   ├── AIService.swift             # Gemini REST 與離線規則
│   │   ├── BuiltInConfig.swift         # 模型與本機 Secrets.plist 讀取
│   │   ├── Secrets.plist               # 本機 Gemini Key（.gitignore，不進 Git）
│   │   ├── AuthService.swift           # 註冊、登入、登出
│   │   └── FocusNotifications.swift    # 專注與休息本機通知
│   ├── Tips/
│   │   └── ReflowTips.swift            # TipKit 提示與共用參數
│   ├── Design/
│   │   └── Theme.swift                 # Palette、字體、卡片、按鈕與版面元件
│   └── Features/
│       ├── Auth/LoginView.swift
│       ├── Focus/FocusView.swift       # 計時器首頁
│       ├── Focus/StartFocusSheet.swift # 三步驟開始＋回歸卡
│       ├── Focus/ActiveSessionView.swift
│       ├── Focus/InterruptionFlowView.swift # 中斷原因＋90 秒回神
│       ├── Focus/BreakTimerView.swift  # 短／長休息
│       ├── Tasks/TasksView.swift       # 今日任務與目前任務
│       ├── Stats/StatsView.swift       # 總覽／帳本、圖表、熱度、週帳單、中斷原因
│       ├── Ledger/LedgerView.swift     # LedgerPanel 與紀錄列
│       ├── Ledger/QuickAddSheet.swift  # 一句話記帳／手動分類
│       ├── Settings/SettingsView.swift
│       └── Settings/HelpSheet.swift    # 說明：AI、資料與隱私、點數、免責
├── Screenshots/                        # 30 張截圖（中／英、淺／深色、Gemini、說明）
├── landing/                            # 介紹網頁（加分項）
├── README.md
└── .gitignore
```

---

## 已知限制與後續規劃

- **沒有使用 Family Controls／Screen Time API**：不自稱能封鎖 App。中斷是自陳加上 `scenePhase` 離開前景偵測，不是系統級封鎖；這是避免企業資格與審核成本的取捨。
- **P2 尚未實作**：App 封鎖、隨機提醒、行事曆同步、一起專注的房間。
- **沒有 HealthKit、Widget、Apple Watch**：列為後續規劃。
- **AI 依賴網路與金鑰**：Key 已內建，但離線、逾時或額度用完時會自動退回離線規則並標示。金鑰編譯在用戶端，正式產品應改走後端代理。
- **資料只在裝置上**：沒有雲端同步；清除 App 或清除資料後無法復原。
- **多語系**：目前為繁體中文與英文；使用者自行輸入的內容不翻譯。

---

## 免責聲明

Reflow 不是醫療或心理治療服務，不會診斷 ADHD 或任何身心狀況。點數只是幫助你觀察節奏的比喻，呼吸練習與回神流程也不是治療。如果分心或情緒持續造成困擾，請尋求專業協助。

---

## 繳交項目

- [x] 原始碼（本資料夾，含 SPM 套件、SwiftData、TipKit、多語系）
- [x] README 與截圖（`Screenshots/`，共 30 張）
- [x] 介紹網頁（`landing/index.html`）
- [ ] 上傳到自己的 GitHub repo（`Reflow/` 目錄）
- [ ] Medium 文章發佈（草稿見對話）
- [ ] Demo 影片／GIF 錄製
- [x] Gemini API Key 內建於 App（打開即用，無需設定）
