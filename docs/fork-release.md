# Fork 发行说明（自动输入分支）

本文件记录本 fork 的**版本号方案**与发行决策。面向使用者的编译与安装步骤在
[INSTALL.md](../INSTALL.md)；来源与修改声明见 [FORK-NOTICE.md](../FORK-NOTICE.md)。

## 当前基线

| 项 | 值 |
|---|---|
| 上游仓库 | [metasequoiaime/msime-windows](https://github.com/metasequoiaime/msime-windows) |
| 上游最新正式版 | **`v0.14.1`**（2026-11-17） |
| 本分支基线 | 上游 `develop` **`27a8e938`**（2026-12-01） |
| 本分支 | `feat/autotype-native` |

## 版本号方案

`0.14.1-f1.a1` 这样的形式：

| 段 | 含义 | 示例 |
|---|---|---|
| `0.14.1` | 上游主线版本基底 | 跟随上游发布更新 |
| `-f1` | 分支代号（自动输入 fork） | 下一个独立功能可用 `f2` |
| `.a1` | 该功能第几次发版 | `a2`、`a3` … |

打包时把完整串传给 `-TargetVersion`：

```powershell
.\Prepare-PackageFiles.ps1 -TargetVersion 0.14.1-f1.a1
.\Compile-Installer.ps1   -TargetVersion 0.14.1-f1.a1
```

`Compile-Installer.ps1` 会把 `-` 之后的后缀剥掉再写 `VersionInfoVersion`
（PE 版本资源只接受数字和点号），所以：

```
安装包文件名   MetasequoiaIME_Setup_v0.14.1-f1.a1.exe
AppVersion    0.14.1-f1.a1      （显示名）
VersionInfo   0.14.1            （PE 版本资源）
```

## 为什么不发布成品、也不签名

`uiAccess="true"` 只在二进制拥有受信任 Authenticode 签名、且装在 Windows 认可位置时才生效。
本地只有自签名证书，带该清单的 Server 会连启动都失败。因此本分支：

1. **不注入 `uiAccess` 清单**（`server/scripts/lcompile-release.ps1` 已移除该步骤；
   上游发布路径由 `scripts/ci/embed-server-manifest.ps1` 单独注入，不受影响）
2. **不发布安装包**，由使用者按 [INSTALL.md](../INSTALL.md) 自行编译

代价：模拟输入无法注入到"以管理员身份运行"的窗口；普通窗口正常。

## 与上游同步

```powershell
git fetch origin
git log --oneline HEAD..origin/develop | Measure-Object -Line   # 落后多少
git log --oneline -10 origin/develop                            # 上游新提交
```

因为本仓库是**独立仓库**而不是 GitHub fork 关系，平台不会提示"上游有新提交"，
需要自己用上面的命令检查。

## 上游架构变更记录（2026-12）

- **WebView2 整体移除**（`refactor: 移除 WebView2，界面只保留 Direct2D (#1013)`）：
  `ui-html/` 消失，设置页改为 `server/src/settings/native/` 下的原生 Direct2D 页面。
- 因此本分支的模拟输入设置区块写在 `native_page_shortcut.cpp` 的「模拟输入」小节，
  用 `BindCheck` / `BindText` / `BindStepper` 绑定 `autotype.*` 配置路径。
- 旧的 WebView2 版本实现在分支 `feat/autotype-hotkey` 上，仅作历史参考，不再维护。
