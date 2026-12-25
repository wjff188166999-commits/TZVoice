TZ语音 iOS 原生 App（未签名工程）
====================================

这是什么
--------
TZ语音的 iPhone 原生版源码 + 自动出包配置。功能：
  · 填电脑端 6 位用户 ID / 配对密码（默认已填 196015 / 557345）
  · 点大按钮说话，iOS 系统语音识别（中文普通话）实时转文字
  · 再点一下 → POST /api/ios/dictate → 文字自动上屏到在线电脑
与安卓版共用同一套服务端（中转 + 后台），服务器依旧不保存、不落库任何文本。

为什么要「未签名 IPA」而不是直接给安装包
----------------------------------------
苹果规定 .app/.ipa 必须用 macOS 上的 Xcode 工具链编译（Windows 上没有 iOS SDK，
无法直接产出 ipa）。所以这里给出两条路，任选其一：
  A. 没有 Mac：推到 GitHub → Actions 云 Mac 自动编出未签名 ipa → 你用爱思助手/自签
     工具用 Apple ID 签名后安装。
  B. 有 Mac：本机 xcodegen generate + Xcode 选自己 Team 直接 Run / Archive。

----------------------------------------------------------------
路线 A：GitHub 云端编出未签名 ipa（约 5 分钟，不需要 Mac）
----------------------------------------------------------------
1. 在 GitHub 新建一个空仓库（私有即可），把本目录（ios/TZVoice）内容推到仓库根：
     cd ios/TZVoice
     git init && git add . && git commit -m "TZVoice iOS"
     git remote add origin https://github.com/<你的账号>/<仓库名>.git
     git push -u origin main
2. 打开仓库 → Actions → 左侧「build-unsigned-ipa」→ Run workflow。
   等 3~5 分钟变绿。
3. 点进这次运行 → 页面底部 Artifacts → 下载 TZVoice-unsigned-ipa.zip，解压得
   TZVoice-unsigned.ipa。
4. 用你自己的签名方式签名后安装（爱思助手 → 工具箱 → IPA 签名 → 用 Apple ID 签名；
   或 ESign / Sideloadly 等）。首次打开需在 iPhone 设置 → 通用 → VPN与设备管理
   里信任对应描述文件，并按提示允许「语音识别」「麦克风」。

说明：第一次用爱思助手 Apple ID 自签会在手机上生成描述文件，7 天/一年有效取决于
账号类型（免费 Apple ID 一般 7 天，需重签）；这是苹果制度，不是 App 问题。
也可以用你自己的开发者证书签：xcodebuild ... DEVELOPMENT_TEAM=<TEAMID>。

----------------------------------------------------------------
路线 B：有 Mac / Xcode
----------------------------------------------------------------
  brew install xcodegen
  cd ios/TZVoice
  xcodegen generate
  open TZVoice.xcodeproj
在 Xcode 的 Signing & Capabilities 里选你的 Team（Bundle ID 可改成自己的唯一 ID），
连上 iPhone 直接 Run，或 Product → Archive 导出 ipa。

----------------------------------------------------------------
代码结构
----------------------------------------------------------------
  project.yml                     XcodeGen 工程描述（生成 TZVoice.xcodeproj）
  TZVoice/App.swift               App 入口
  TZVoice/ContentView.swift       单页 UI：配对输入 + 说话大按钮 + 听到的内容
  TZVoice/DictationController.swift 语音识别（SFSpeechRecognizer + AVAudioEngine）、
                                  POST /api/ios/dictate
  .github/workflows/build-unsigned-ipa.yml  云编译未签名 ipa 的工作流

接口说明（与快捷指令共用）
  POST http://119.91.228.250:47830/api/ios/dictate
  {"pair_id":"196015","pair_password":"557345","text":"识别出的文字"}
  200 {"ok":true,"chars":N,"pc":"BBDS-1F0A"}
  401/404/503 为密码错 / 配对码不存在 / 电脑端不在线。
