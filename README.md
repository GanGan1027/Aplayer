# Aplayer

> 源码仓库：<https://github.com/GanGan1027/Aplayer> · 当前正式版本：**7.12.0**

> **二改声明**  
> Aplayer 是基于 [zzyoxml/md3Music](https://github.com/zzyoxml/md3Music) 的**二次修改版本（二改版）**。本仓库不是上游官方发行版，与原作者及任何音乐服务平台均无隶属、授权或背书关系。详细说明见 [NOTICE.md](NOTICE.md)。

Aplayer 是一个面向 Android / 桌面的本地与网易云音乐播放器，采用 Miuix / 液态玻璃界面，支持自定义 LX 音源扩展。

> **本正式版不内置任何音源脚本。** 在线内容播放依赖用户自行导入、且有权使用的第三方 LX 音源。本仓库只发布源码，不发布 GitHub Release，也不提供预编译安装包。

## 主要功能

- 网易云音乐账号登录（二维码 / 网页 / Cookie），搜索、每日推荐、私人 FM、排行榜、推荐歌单、喜欢的音乐与网易云在线歌单。
- 自定义 LX 音源导入、启用、管理与 `.lxmc` 歌单导入/导出。
- 本地音乐库、歌单、播放队列与全格式播放。
- Miuix / 液态玻璃视觉、LaunchPad 功能入口、可自定义主页 Tab。
- 播放详情页、歌词排版与动态效果、听歌统计与收听回顾。
- 支持本地听歌记录统计，不依赖音乐平台账号。

本正式版已移除原项目依赖的旧版音乐服务端、账号链路、历史入口与相关资源。所有旧平台数据与账号不会自动迁移，也不会向任何旧服务上传数据。

## 构建

```bash
flutter pub get
flutter build apk --release --flavor lite --target-platform android-arm64 --split-per-abi --no-pub
```

环境：Flutter 3.x、Android SDK（compileSdk 36）、JDK 17。

## 许可与声明

- 原项目版权、许可与署名归原作者及原贡献者所有；本二改版沿用原项目的开源许可证，详见 [LICENSE](LICENSE)。
- 本项目不提供任何音源脚本、音频文件或破解内容；请自行确认导入内容的来源与授权。
- 本仓库仅推送源代码，不创建 Releases，也不上传 APK / AAB 等构建产物。
