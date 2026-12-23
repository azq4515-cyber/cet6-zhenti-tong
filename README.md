# 六级真题通（CET6 ZhenTiTong）

面向大学英语六级（CET-6）备考的 HarmonyOS NEXT 应用，使用 **ArkTS + ArkUI** 声明式开发，采用“信息流 + 真题详情页”的产品结构，内置 15 套历年真题、离线词典与听力音频，支持点词查词、生词本、听力精听、练习判分、错题本与本地复习清单。

> 《移动软件开发》课程大作业 · 信息流方向  
> 作者：luolin

## 界面预览

| 首页信息流 | 真题详情（听力） | 生词本 |
| :---: | :---: | :---: |
| ![首页信息流](docs/images/preview-home.png) | ![真题详情（听力）](docs/images/preview-listening.png) | ![生词本](docs/images/preview-wordbook.png) |

| 选择城市（地址页） | 今日复习清单 | 我的 |
| :---: | :---: | :---: |
| ![选择城市](docs/images/preview-city.png) | ![今日复习清单](docs/images/preview-review.png) | ![我的](docs/images/preview-profile.png) |

## 功能特性

- **首页信息流**：15 套真题（2024-06 至 2026-06）以卡片列表展示，支持年份 / 月份 / 卷别与关键词筛选、下拉刷新、到底提示、自定义滚动条拖动与右下角回顶；卡片显示最新标签、收藏星标与学习进度。
- **真题详情页**：写作、听力、阅读、翻译四模块页签，支持点击与左右滑动同步切换，并记住上次阅读页签；支持中英译文逐段对照。
- **点词查词**：阅读与听力原文英文单词可点击，调用离线词典（26 个分片、支持词形还原）在词旁气泡展示音标、释义、近义词与例句，并支持系统 TTS 朗读与一键加入生词本。
- **生词本**：按时间或按掌握度排序，支持“生疏 / 模糊 / 掌握”三档掌握度标记与删除。
- **听力播放器**：基于 AVPlayer，支持播放暂停、拖动进度、0.75x / 1.0x / 1.25x / 1.5x 倍速、前后 10 秒跳转、30 秒片段循环与播放位置记忆。
- **练习模式与模拟计时**：35 道单项选择题（听力 1–25、仔细阅读 46–55）点选作答，130 分钟倒计时（最后 5 分钟变红、归零自动交卷），交卷后自动判分并显示对错样式，支持重做。
- **错题本与本地复习清单**：答错 / 未作答题目自动进入错题本并生成基于本地数据的讲评；“今日复习清单”汇总错题回顾、生词巩固与推荐练习，不调用外部网络或大模型接口。
- **真题内查找**：输入关键词遍历四个模块的文本块，不区分大小写匹配并高亮，点击结果定位到对应模块页签。
- **定位与地址页**：声明并动态申请粗略 / 精确定位权限，自动定位当前城市；地址页支持搜索、热门城市与字母索引，选择后回写首页。
- **底部页签**：首页 / 生词本 / 我的三页签切换，自定义页签样式与切换过渡；“我的”页签提供学习概览与各学习入口。

功能划分与页面流程见下图：

![功能模块划分](docs/images/fig1-functions.png)

![页面跳转与核心流程](docs/images/fig2-flow.png)

## 技术栈

| 类别 | 使用内容 |
| --- | --- |
| 开发语言与框架 | ArkTS、ArkUI 声明式范式、Stage 模型 |
| 页面与导航 | Navigation / NavPathStack、Tabs + TabsController、List + LazyForEach、Refresh、Scroll |
| 状态管理 | @State、@Prop、@Link、@StorageLink、@Watch、AppStorage、PersistentStorage |
| 本地存储 | Preferences（生词本、学习进度、作答记录、错题本、掌握度、播放位置、城市与设置） |
| 系统能力 | AVPlayer（MediaKit）、LocationKit、AbilityAccessCtrl、TextToSpeech、ResourceManager rawfile |
| 构建工具 | DevEco Studio、hvigor |

## 工程结构

```text
.
├─ CET6ZhenTiTong/                     # HarmonyOS NEXT 工程（可直接导入 DevEco Studio）
│  ├─ AppScope/
│  ├─ entry/src/main/
│  │  ├─ ets/
│  │  │  ├─ common/                    # 常量、颜色与存储键
│  │  │  ├─ entryability/              # EntryAbility
│  │  │  ├─ model/                     # 试卷、城市、词典、学习数据模型
│  │  │  ├─ pages/                     # 首页、真题详情、地址页、生词本、错题本、复习清单
│  │  │  ├─ service/                   # 试卷仓库、词典、生词本、学习数据、定位、朗读
│  │  │  ├─ view/                      # 卡片、题目、播放器、生词面板、点词气泡等
│  │  │  ├─ view/module/               # 写作 / 听力 / 阅读 / 翻译模块视图
│  │  │  └─ viewmodel/                 # 列表数据源与试卷视图模型
│  │  ├─ resources/rawfile/
│  │  │  ├─ papers/                    # 15 套真题 JSON（约 0.9 MB）
│  │  │  ├─ audio/                     # 15 段听力 MP3（约 326.4 MB）
│  │  │  ├─ dict/                      # 26 个离线词典分片（约 6.2 MB）
│  │  │  └─ cities.json                # 城市数据
│  │  └─ module.json5                  # 模块配置与定位权限声明
│  └─ build-profile.json5 / oh-package.json5 / hvigorfile.ts
├─ docs/
│  ├─ 广东技术师范大学课程设计报告-六级真题通.docx
│  ├─ 六级真题通-分析与设计文档.md
│  ├─ 六级真题通-UI设计文档.md
│  ├─ 六级真题通-页面操作文档.md
│  ├─ 六级真题通-附加功能设计说明.md
│  └─ images/                          # README 与报告插图
└─ .gitignore
```

## 快速开始

### 环境要求

- DevEco Studio（HarmonyOS SDK API 12，compatibleSdkVersion 5.0.0(12)）
- HarmonyOS NEXT 模拟器或真机（设备类型：phone）

### 运行步骤

1. 使用 DevEco Studio 打开 `CET6ZhenTiTong` 目录，等待工程同步完成。
2. 首次运行前在 DevEco Studio 中完成自动签名（Project Structure → Signing Configs → Automatically generate signature）。仓库已移除本机签名配置，不会包含任何证书或密码。
3. 选择模拟器或真机，运行 `entry` 模块。

### 命令行构建

配置好 DevEco Studio 的 SDK、hvigor 与内置 JBR 后，在 `CET6ZhenTiTong` 目录执行：

```bash
hvigorw --mode module -p product=default -p module=entry@default assembleHap --analyze=normal --parallel --incremental --no-daemon
```

## 文档

- [课程设计报告（Word）](docs/广东技术师范大学课程设计报告-六级真题通.docx)
- [分析与设计文档](docs/六级真题通-分析与设计文档.md)
- [UI 设计文档](docs/六级真题通-UI设计文档.md)
- [页面操作文档](docs/六级真题通-页面操作文档.md)
- [附加功能设计说明](docs/六级真题通-附加功能设计说明.md)

## 说明

- 应用完全离线运行，真题、听力、词典与城市数据均位于 `entry/src/main/resources/rawfile`，不依赖后端服务，也不接入任何外部 AI 接口。
- 听力音频共约 326 MB，因此仓库体积较大；克隆时请耐心等待。
- 自动判分覆盖 35 道单项选择题；选词填空与长篇阅读匹配目前以阅读对照形式展示，不计入得分。
- 本仓库为课程作业提交版本，签名证书、构建产物（`.hvigor`、`.idea`、`entry/build`）与本地路径配置均已排除。
