# 科大课表（Flutter + FlClash `prism_ui` 跨平台重构版）

完全复刻 **FlClash** 技术栈：**Flutter 3.50 + Dart 3.14 + Riverpod + 官方 `prism_ui`（Liquid Glass 液态玻璃设计系统）**，单套 Dart 代码覆盖 Android / Windows / Web / macOS / iOS。

## 架构目录

```
keda-kebiao-flutter/
├── plugins/prism_ui/       # FlClash 官方 prism_ui 设计系统（含 liquid_glass.frag 着色器）
├── lib/
│   ├── main.dart           # ProviderScope + PrismApp + 移动端 NavigationDock / 桌面端 NavigationSidebar
│   ├── models/models.dart  # 课表、调课叠加、多学期、提醒、PrismAppearance 数据模型
│   ├── core/
│   │   ├── parser.dart     # 湖南科大教务 HTML/JSON/classTime 解析与跨午休拆分/相邻合并
│   │   ├── hnust_client.dart # 纯 Dart CAS RSA(PKCS#1 v1.5) 登录 + 302/软跳转抠 token
│   │   ├── schedule_engine.dart # 自定义加课/调课/隐藏叠加、多学期、倒计时、.ics 导出
│   │   └── diag.dart       # 脱敏诊断日志
│   ├── providers/app_provider.dart # Riverpod 状态管理 + SharedPreferences 持久化
│   └── ui/
│       ├── l10n.dart       # prism_ui 中文字符串代理
│       ├── glyphs.dart     # 基于 prism_ui 矢量引擎的自绘线性图标
│       ├── login_page.dart # 登录页（本部/潇湘切换 + 演示模式）
│       ├── timetable_page.dart # 8×12 周课表 + 点击加课/调课/隐藏抽屉
│       ├── today_page.dart # 今日日程 + 实时进度条 + .ics 导出
│       ├── courses_page.dart # 全学期课程搜索与汇总
│       └── settings_page.dart # Prism 外观（鲜明/浸润/柔和/纯净、主题色、Liquid Glass）、多学期、提醒
└── test/core_test.dart     # 单元测试
```

## 运行方式

```powershell
# 运行单元测试与静态分析
$env:PATH = "C:\Users\sekai\.local\flutter\bin;$env:PATH"
$env:PUB_HOSTED_URL = "https://pub.flutter-io.cn"
$env:FLUTTER_STORAGE_BASE_URL = "https://storage.flutter-io.cn"
flutter test
flutter analyze

# 生成并运行 Web / Windows / Android 平台工程
flutter create --platforms=web,android,windows --no-overwrite .
flutter run -d chrome
```
