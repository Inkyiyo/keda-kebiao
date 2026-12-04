<p align="center">
  <img src="docs/app-icon.png" width="96" height="96" alt="科大课表 Prism UI 图标" />
</p>

<h1 align="center">科大课表 · v2 (Flutter + FlClash Prism UI)</h1>

<p align="center">
  湖南科技大学移动教务课表原生跨平台重构版 · 采用与 <b>FlClash</b> 同款的 <code>Flutter + Riverpod + prism_ui</code>（Liquid Glass 液态玻璃设计系统）。<br/>
  登录一次，5 路并发秒拉全学期课表，之后打开就是这一周。
</p>

<p align="center">
  <a href="https://github.com/Inkyiyo/keda-kebiao/releases/download/v2.0.4-prism/keda-kebiao-v2.0.4-prism.apk"><b>下载最新正式签名 APK (v2.0.4-prism)</b></a>
  · 支持 Android 8.0+ · 纯本机 Dart 直连教务，无需任何电脑端或第三方服务器
</p>

---

## 桌面小组件预览（全新 Bento 布局）

![桌面小组件预览](docs/preview-widgets.png)

- **「下一节课」Prism 卡片**：与「今日课表」统一的冰蓝通透白底卡片，右上角蔚蓝实心实时秒级倒计时胶囊、大号课程主标题、底部今日余课数与教室胶囊标签。
- **「今日课表」Bento 卡片**：顶部大号日期数字与今日节数徽章 + 每节课独立的圆角浮起卡片 + 底部明日首课预告胶囊；添加小组件面板内置对应高清卡片预览图。

---

## 它能做什么

- **FlClash 同款 Prism UI 液态玻璃体验**：
  - 直接集成 FlClash 官方 `prism_ui`（自带 `liquid_glass.frag` GLSL 实时折射着色器，全局强制开启 Liquid Glass，锁定经典蔚蓝 `#007AFF`）。
  - 移动端底部悬浮 Liquid Glass `NavigationDock`，桌面端自动切换为可折叠 `NavigationSidebar`。
  - 支持「跟随系统 / 浅色 / 深色」以及 `鲜明 (vivid)` / `浸润 (tinted)` / `柔和 (soft)` / `纯净 (monochrome)` 四种 Prism 色彩风格。
- **5 路并发预拉取全学期课表**：登录后自动以 5 并发批量拉取 1–20 周课表并落盘缓存，翻周零等待；App 冷启动优先秒画本地缓存并在后台静默校对。
- **周视图课表 + 自由调课/加课**：
  - 8 列 × 12 节响应式网格，课程按起止节次跨行、跨午休自动拆分、相邻同课自动合并，今天高亮，左右滑动或点顶栏箭头切周。
  - 点击任意空白格可直接**添加自定义课程**（支持 `1-16`、`3-15|单`、`2-14|双` 等周次规则）；点击任意课程块可查看详情、**调课/改教室**或**本周隐藏**。
- **全学期课程统计（含剩余节次与剩余上课日期）**：实时搜索课程名/教师/教室，展示每门课的 `共 X 节 · 已上 Y 节 · 还剩 Z 节`、进度条以及接下来的**剩余上课日期列表**（结课后标注「已结课」）。
- **今日日程与 `.ics` 导出**：顶部实时显示当前上课进度或距离下一节课的分钟倒计时，支持一键复制标准 RFC 5545 `.ics` 日历内容导入系统日历。
- **多学期管理与上课提醒**：自由新建/切换/删除多学期档案，支持早课叫醒与课前提醒开关配置。
- **演示模式**：没有账号也可在登录页点击「先体验演示课表」完整体验全部功能。

---

## 登录与课表协议链路

100% 保留原版经真机验证过的湖南科大移动教务直连链路，由纯 Dart 实现（不依赖任何中转服务）：

```
学号 + 密码
  → ① GET /cas/login 获取 execution
  → ② GET /cas/jwt/publicKey 获取 RSA 公钥，使用 pointycastle PKCS#1 v1.5 加密并加 __RSA__ 前缀，POST /cas/login
  → ③ 关闭自动重定向，手动跟随 302 链与 HTML/JS 软跳转（最多 12 跳），依次从 URL / Location / Cookie / 响应体提取教务 token
  → ④ 访问落地页收全教务站点 JSESSIONID Cookie
  → ⑤ POST /Get_sjkbms 获取默认作息模式 kbjcmsid
  → ⑥ POST /student/curriculum?week=&kbjcmsid= 并发拉取全学期课表（Header 带 token）
  → ⑦ 兼容 item 数组/对象嵌套与平铺 courses 兜底解析，输出统一结构并同步刷新 Android 桌面小组件
```

### 已内置处理的教务系统坑点

| 坑点 | 本分支处理位置 |
| --- | --- |
| 明文密码必报「解密字符串时遇到异常」 | `lib/core/hnust_client.dart`：`rsaEncryptPassword`（PKCS#1 v1.5 + `__RSA__` 前缀） |
| 门户 `idToken` 与教务 `token` 不互通 | 只走 CAS → `loginSso` 跳转链抠教务 `token` |
| `/student/curriculum` 与 `getSycurriculum` 长得一样 | 仅调用 `/student/curriculum` |
| `classTime` 紧凑数字串（如 `"30304"`、`"03040506"`） | `lib/core/parser.dart`：`parseSectionsFromClassTime` |
| `item` 为空时课程藏在平铺 `courses` 数组 | `lib/core/parser.dart`：`normalizeCurriculum` 兜底分支 |
| 教务系统仅支持明文 HTTP（校外需连 VPN） | `AndroidManifest.xml` 已显式开启 `usesCleartextTraffic="true"` |
| Android 覆盖更新后旧着色器缓存导致灰屏 | `MainActivity.kt` 检测 APK 更新时间戳自动清理 `cacheDir`/`codeCacheDir`（保留登录数据） |

---

## 目录结构

```
keda-kebiao-flutter/
├── plugins/prism_ui/                  # FlClash 官方 prism_ui（含 liquid_glass.frag 着色器）
├── lib/
│   ├── main.dart                      # ProviderScope + PrismApp + NavigationDock / NavigationSidebar
│   ├── models/models.dart             # 课表、调课叠加、多学期、提醒、外观数据模型
│   ├── core/
│   │   ├── hnust_client.dart          # 纯 Dart CAS RSA 登录、落地页 Cookie 与教务 API
│   │   ├── parser.dart                # HTML/JSON/classTime 解析、跨午休拆分、相邻合并
│   │   ├── schedule_engine.dart       # 调课叠加、剩余上课日期统计、倒计时、.ics 导出
│   │   └── diag.dart                  # 环形脱敏诊断日志
│   ├── providers/app_provider.dart    # Riverpod 状态管理、5 路并发预拉取、小组件同步桥
│   └── ui/
│       ├── login_page.dart            # 极简无边框分组卡片登录页
│       ├── timetable_page.dart        # 8×12 周课表 + 点击加课/调课/隐藏抽屉
│       ├── today_page.dart            # 今日日程、实时进度卡与 .ics 导出
│       ├── courses_page.dart          # 全学期课程搜索、进度条与剩余上课日期
│       ├── settings_page.dart         # Prism 风格切换、多学期管理、提醒与日志复制
│       ├── glyphs.dart                # 基于 prism_ui 矢量引擎的自绘线性图标
│       └── l10n.dart                  # prism_ui 中文字符串代理
├── android/
│   └── app/src/main/
│       ├── kotlin/cn/kebiao/keda_kebiao/
│       │   ├── MainActivity.kt        # 更新清缓存保护 + MethodChannel 小组件刷新桥
│       │   ├── WidgetStore.kt         # 读取 FlutterSharedPreferences 课表快照
│       │   ├── NextClassWidget.kt     # 「下一节课」Bento 桌面小组件
│       │   └── TodayWidget.kt         # 「今日课表」Bento 桌面小组件
│       └── res/                       # 新版液态玻璃图标、Bento 小组件布局与预览图
├── docs/                              # 自述文件配图
└── test/                              # 核心协议单元测试与移动端视口 Widget 测试
```

---

## 本地开发与打包

环境要求：**Flutter >= 3.47.0**（推荐 3.50.1）、**Dart >= 3.10.0**、**JDK 17**、**Android SDK (Platform 35/36)**。

```bash
# 1. 拉取依赖、静态分析与运行全部测试
flutter pub get
flutter analyze
flutter test

# 2. 编译 Release APK
flutter build apk --release

# 3. 使用正式密钥对齐并签名（首次需用 keytool 生成 .secrets/kebiao-release.jks）
zipalign -f -p 4 build/app/outputs/flutter-apk/app-release.apk aligned.apk
apksigner sign --ks .secrets/kebiao-release.jks --ks-key-alias kebiao \
  --v2-signing-enabled true --v3-signing-enabled true \
  --out dist/keda-kebiao-v2.0.4-prism.apk aligned.apk
```

---

## 诊断日志与隐私

- 账号密码仅直接提交至湖南科技大学官方统一身份认证 `cas-i.hnust.edu.cn`，不经过任何第三方服务器。
- 所有课表缓存、自定义加课与多学期配置均只保存在本机 `SharedPreferences`。
- 遇到登录或课表拉取异常时，可在底部「我的」→「复制脱敏诊断日志」一键复制，日志写入时已自动对密码、`token`、`ticket`、`execution` 及学号后 6 位打码。

---

## 排错速查

| 现象 | 原因与处理 |
| --- | --- |
| 一直加载或提示连接超时 | 教务接口 `kdfw.hnust.edu.cn` 仅限校内网访问，校外请先连学校 VPN |
| 课程统计不全 | 点「课程」页右上角「并发校对」，等待 5 路并发扫描完 1–20 周即可 |
| 桌面小组件未立即刷新 | 打开一次 App（或点右上角刷新按钮），会通过 `MethodChannel` 立即同步最新课表 |
| 覆盖安装旧版本提示签名不一致 | 仅 v1 与 v2 包名/签名不同，卸载旧版后安装新版；v2 后续版本均使用同一把发布密钥可直接覆盖 |

---

非官方应用，仅供个人课表查询。核心协议逆向与踩坑沉淀详见原分支 `docs/踩坑记录.md`。
