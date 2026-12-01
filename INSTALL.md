# 水杉输入法 · 自动输入分支 — 本地编译与安装

> ## 关于本仓库
>
> 本仓库是 **水杉输入法 Windows 端**的一个**修改版本**，原始作品来自
> [**metasequoiaime/msime-windows**](https://github.com/metasequoiaime/msime-windows)
> （官网 <https://msime.app>）。**原作的著作权归上游作者与贡献者所有**，本仓库的维护者不是原作者，
> 与上游项目方没有隶属关系，本仓库也不代表上游。
>
> 本仓库继续以 **GPL-3.0** 分发（`LICENSE` 为上游原件，未作修改），并按 GPL-3.0 § 5(a)
> **显著声明改动了原作的源文件及其日期** —— 完整的来源、修改清单与许可说明见
> [**FORK-NOTICE.md**](FORK-NOTICE.md)。
>
> 本仓库**不发布成品安装包、不做代码签名**；需要的用户请按下文自行编译。
> 如果需要签名版本，或希望功能进入上游，请走[上游项目](https://github.com/metasequoiaime/msime-windows)的渠道。

本仓库相对上游新增了**模拟输入（按键注入）**功能：按一个全局热键，把配置里的预置文本逐字符键入当前窗口。

## ⚠️ 先读这一段：为什么必须你自己编译

**本分支的安装包没有任何代码签名。**

水杉的 Server 需要 `uiAccess="true"` 清单才能让候选窗浮在高权限窗口之上，而 `uiAccess`
**只在二进制拥有受信任的 Authenticode 签名时才生效**。没有受信任签名时，带这个清单的 exe
会连启动都失败（watchdog 用 `ShellExecuteEx` 拉起它时拿不到进程），表现为"中文输入整个坏掉"。

所以本分支：**不注入 `uiAccess` 清单**，让 Server 能正常启动；**不发布成品安装包**，请自行编译。

由此带来两个你需要接受的限制：

| 限制 | 后果 |
|---|---|
| 没有签名 | 自己编译的产物不会有"未知发布者"问题，但部分安防软件可能更啰嗦 |
| 没有 `uiAccess` | **模拟输入无法注入到"以管理员身份运行"的窗口**（普通窗口完全正常） |

> **上游架构提示（2026-12 起）**：上游已**整体移除 WebView2**，界面改为纯 Direct2D 原生绘制，
> 设置窗口是 `server/src/settings/native/` 下的原生页面，`ui-html/` 目录已不存在。
> 因此本分支**不需要 Node.js / pnpm / 前端构建**，设置页随 Server 一起编译。

---

## 一、准备工具链

全部装好大约需要 **30–60 分钟**（主要是下载与首次编译）。下表是实测通过的版本。

| 工具 | 版本要求 | 说明 |
|---|---|---|
| **Visual Studio 2026** | Community 即可，需勾选「使用 C++ 的桌面开发」 | 实测 MSVC **14.51.36231**、Windows SDK **10.0.26100.0**。必须 VS 2026：工程用 `Visual Studio 18 2026` 生成器 |
| **CMake** | ≥ 4.2（实测 4.4.4） | `cmake --version` |
| **vcpkg** | 最新即可 | 设 `VCPKG_ROOT` 环境变量。首次 configure 需联网拉依赖 |
| **Boost** | 1.93（实测） | **不能从 vcpkg 清单装**，见下 |
| **Python** | 3.10+（实测 3.14.7） | 需 `pypinyin`：`python -m pip install pypinyin` |
| **Inno Setup** | **6.6 或更高**（实测 6.7.3） | 打安装包用；还需补中文语言文件，见下 |
| **GitHub CLI (`gh`)** | 最新（实测 2.102.0） | **用于拉词库**，`product_lock.py` 会调用它 |

### vcpkg

```powershell
git clone https://github.com/microsoft/vcpkg C:\Apps\vcpkg
C:\Apps\vcpkg\bootstrap-vcpkg.bat
[Environment]::SetEnvironmentVariable('VCPKG_ROOT','C:\Apps\vcpkg','User')
```

> 首次 configure 时 vcpkg 要访问 `github.com` 与 `raw.githubusercontent.com`。
> 国内网络如果直连失败（`Could not resolve hostname`），先给当前终端设代理再重试：
> `$env:HTTP_PROXY='http://127.0.0.1:7890'; $env:HTTPS_PROXY=$env:HTTP_PROXY`

### Boost 怎么装（容易被卡住的一步）

Boost 是**静态链接但没写进 `server/vcpkg.json`**，不能用 manifest 模式装。triplet
**必须是 `x64-windows-static-md`，不能是 `x64-windows-static`**：`Boost_USE_STATIC_LIBS ON`
要静态 Boost 库，而项目其余部分用**动态 CRT**；纯 static triplet 会让 Boost 也切到静态 CRT，
链接时报 **LNK2038 RuntimeLibrary 不匹配**。

```powershell
C:\Apps\vcpkg\vcpkg install boost-locale:x64-windows-static-md boost-json:x64-windows-static-md
[Environment]::SetEnvironmentVariable('BOOST_ROOT','C:\Apps\vcpkg\installed\x64-windows-static-md','User')
```

<details>
<summary>或者自己 bootstrap Boost</summary>

```powershell
cd C:\Apps\Boost
git submodule update --init --recursive    # 不拉子模块时 bootstrap.bat 会报"不是内部或外部命令"
.\bootstrap.bat
.\b2 -j8 address-model=64 architecture=x86 variant=release `
      link=static runtime-link=shared threading=multi --with-locale --with-json
[Environment]::SetEnvironmentVariable('BOOST_ROOT','C:\Apps\Boost\stage','User')
```
</details>

### Inno Setup 的中文语言文件

```powershell
$env:Path += ';C:\Users\<你>\AppData\Local\Programs\Inno Setup 6'   # 换成你的实际安装路径
.\scripts\ci\install-inno-language.ps1
```

不补的话编译安装包会报 `Couldn't open include file "...\Languages\ChineseSimplified.isl"`。

---

## 二、获取源码与数据

```powershell
git clone --recurse-submodules <你 fork 的仓库地址> msime-windows
cd msime-windows
# 若忘了 --recurse-submodules
git submodule update --init --recursive
```

> `vendor/opencc` 和 `vendor/cpp-pinyin` 是 submodule，**不拉会编译失败**。

### 词库（完整安装包需要）

```powershell
python scripts/product_lock.py fetch-dictionaries --staging-root .
python scripts/product_lock.py verify-dictionaries MetasequoiaImeDict/out
```

需要 `gh auth login`。**只想验证功能可以先跳过**，走第三节的轻量打包。

### 语言模型与神经模型（完整安装包需要）

```powershell
powershell -File scripts\build-language-model.ps1
powershell -File scripts\download-neural-model.ps1
```

两者都是 `curl` 匿名下载（不需要 `gh`），幂等，摘要对得上就直接返回。

---

## 三、编译

打开**新的** PowerShell（让 `VCPKG_ROOT` / `BOOST_ROOT` 生效），然后：

### 3.1 编译 Server（含设置进程）

```powershell
cmake -S server -B server/build-release -G "Visual Studio 18 2026" -A x64 `
  -DCMAKE_TOOLCHAIN_FILE="$env:VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake" `
  -DVCPKG_TARGET_TRIPLET=x64-windows `
  -DBoost_ROOT="$env:BOOST_ROOT"

cmake --build server/build-release --config Release --target MetasequoiaImeServer MetasequoiaImeSettings --parallel
```

首次约 **10–20 分钟**（vcpkg 装依赖 + 全量编译），之后增量很快。

> 也可以用仓库自带的 `server\scripts\lcompile-release.ps1`，它做同样的 configure + build。
> 本分支已把该脚本里「注入 uiAccess 清单」那一步**移除**（否则本地构建的 Server 起不来）；
> 上游发布路径不经过它，而是由 `scripts/ci/embed-server-manifest.ps1` 单独注入。
>
> 设置页是原生 Direct2D 界面，**不再需要 Node.js / pnpm / tsc**，随 Server 一起编出来。

### 3.2 编译 TSF DLL（x64 与 x86 都要）

```powershell
# x64
cmake -S windows -B windows/build64-release -G "Visual Studio 18 2026" -A x64 `
  -DCMAKE_TOOLCHAIN_FILE="$env:VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake" `
  -DVCPKG_TARGET_TRIPLET=x64-windows-static
cmake --build windows/build64-release --config Release --target MetasequoiaImeTsf --parallel

# x86
cmake -S windows -B windows/build32-release -G "Visual Studio 18 2026" -A Win32 `
  -DCMAKE_TOOLCHAIN_FILE="$env:VCPKG_ROOT/scripts/buildsystems/vcpkg.cmake" `
  -DVCPKG_TARGET_TRIPLET=x86-windows-static
cmake --build windows/build32-release --config Release --target MetasequoiaImeTsf --parallel
```

> TSF 侧用**静态 CRT**（`x64-windows-static`）；Server 侧用**动态 CRT** + `x64-windows`。
> 两者不能合并到一个 build tree，所以是两个独立 CMake 工程，这是有意设计。

### 3.3 打包

```powershell
cd installer
.\Prepare-PackageFiles.ps1 -TargetVersion 0.14.1-f1.a1
.\Sign-PackageBinaries-Local.ps1        # 可选：用本机自签测试证书签包内 EXE/DLL
.\Compile-Installer.ps1 -TargetVersion 0.14.1-f1.a1
```

产物：**`installer\Output\MetasequoiaIME_Setup_v0.14.1-f1.a1.exe`**

**版本号约定**（本分支）：

| 段 | 含义 | 示例 |
|---|---|---|
| `0.14.1` | 上游主线版本基底 | 跟随上游发布 |
| `-f1` | 分支代号（自动输入） | 下一个独立功能可用 `f2` |
| `.a1` | 该功能第几次发版 | `a2`、`a3` … |

`VersionInfoVersion`（PE 版本资源）只接受数字和点号，`Compile-Installer.ps1` 会自动剥掉
`-` 之后的后缀，所以显示名带分支标记、版本资源仍是 `0.14.1`。

#### 轻量路径（只验证功能）

**仍需完成 3.1–3.2 的编译**，只跳过第二节的数据准备：

```powershell
cd installer
.\Prepare-PackageFiles.ps1 -TargetVersion 0.14.1-f1.a1 -Light
.\Compile-Installer.ps1 -TargetVersion 0.14.1-f1.a1 -Light
```

---

## 四、安装

```powershell
cd installer
.\Install.ps1 -TargetVersion 0.14.1-f1.a1
```

或双击 `installer\Output\` 下的安装包。安装程序会申请管理员权限（Inno 运行时提权），
把 TSF DLL 装到系统目录、注册文本服务与 `Metasequoia IME Watchdog` 计划任务，
数据文件放到你选择的数据目录（默认 `%LOCALAPPDATA%\metasequoiaime`）。

卸载：控制面板 → 程序和功能 → **Metasequoia IME**，或运行安装目录下的 `unins000.exe`。

---

## 五、验证功能

### 5.1 先确认 Server 在运行

任务管理器里应有 **`MetasequoiaImeServer.exe`**；没有它中文输入也会坏（TSF 只是前端）。

若闪退，先确认这个 exe 的清单里**没有** `uiAccess="true"`：

```powershell
$mt = Get-ChildItem 'C:\Program Files (x86)\Windows Kits\10\bin\*\x64\mt.exe' |
      Select-Object -First 1 -ExpandProperty FullName
& $mt -nologo -inputresource:"C:\Program Files\metasequoiaime\server\MetasequoiaImeServer.exe;#1" -out "$env:TEMP\srv.xml"
Select-String -Path "$env:TEMP\srv.xml" -Pattern 'requestedExecutionLevel'
```

若显示 `uiAccess="true"`，用 3.1 重新编译 Server（本分支的 `lcompile-release.ps1` 已不再注入）。

### 5.2 配置模拟输入

打开设置 → **快捷键** 页 → 底部「**模拟输入**」区块：

| 项 | 说明 |
|---|---|
| 启用模拟输入 | 总开关，默认关闭 |
| 触发热键 | 文本形式，例如 `ctrl+shift+alt+v`；留空表示不触发 |
| 预置文本 | 可多行，失焦/回车后写入配置 |
| 每个字符之间的间隔（毫秒） | 0 = 全速；再按一次热键可中断 |
| 换行发送真实 Enter | 文本里的换行是否发真 Enter |

配置落在数据目录的 `config.toml`：

```toml
[autotype]
enabled = true
hotkey = "ctrl+alt+p"
text = "要输入的内容"
send_enter = true
char_delay_ms = 30
```

保存后 Server 最迟 **300 ms** 内重新加载。

### 5.3 用测试页验证「绕过粘贴」

仓库根目录的 [`autotype-test.html`](autotype-test.html) 是自包含测试页（双击打开）：

1. 焦点放进 **② 禁止粘贴** 输入框（该字段用 `preventDefault()` 拦掉 `paste`）
2. 先按 `Ctrl+V` → 被拦住，`paste` 计数 +1、内容不变
3. 按你配置的热键 → **文字应被逐字键入，且 `paste` 计数保持 0**
4. 点「判定当前状态」

**判定原理**：内容进来了、但 `paste` 计数为 0 → 走的是按键注入，不是剪贴板。

| 字段 | 预期 | 原因 |
|---|---|---|
| ① 普通输入框 | ✅ 成功 | 对照组 |
| ② **禁止粘贴** | ✅ **成功** | 核心判据 |
| ③ 禁止一切输入 | ✅ 仍可写入 | `preventDefault()` 挡不住 Unicode 注入 |
| ④ `readonly` | ❌ 不写入 | 不可编辑元素 |
| ⑤ `disabled` | ❌ 不写入 | 无法获得焦点 |
| ⑥ 多行 | ✅ 成功 | 换行/Enter 行为 |
| ⑦ contenteditable | ✅ 成功 | 需先点进 div 让光标出现 |

> 能绕过的是「禁止粘贴」，不是「禁止输入」。④⑤ 这类字段任何真输入法都写不进去。

---

## 六、常见问题

| 现象 | 原因与解法 |
|---|---|
| `bootstrap.bat 不是内部或外部命令` | Boost 仓库 submodule 没拉 |
| `LNK2038 RuntimeLibrary 不匹配` | Boost 必须用 `x64-windows-static-md` |
| vcpkg 报 `Could not resolve hostname` | 网络问题，给终端设 `HTTP_PROXY`/`HTTPS_PROXY` 后重试 |
| `Couldn't open include file "...ChineseSimplified.isl"` | 没跑 `scripts/ci/install-inno-language.ps1` |
| 编译过了，但装完 Server 不启动 | 该 exe 带了 `uiAccess="true"`，见 5.1 |
| `fetch-dictionaries` 报 `[WinError 2]` | 没装 `gh` 或没 `gh auth login` |
| 热键按了没反应 | ① `config.toml` 里 `enabled=true` 且 `text` 非空；② Server 在跑；③ 热键格式正确（如 `ctrl+alt+p`） |
| 能输入普通窗口、不能输入管理员窗口 | **预期行为**，无签名时 `uiAccess` 不生效 |

---

## 七、目录速查

| 路径 | 内容 |
|---|---|
| `server/` | 常驻后端：配置、词库、窗口、原生设置页（`src/settings/native/`）、IPC |
| `windows/` | TSF 文本服务 DLL |
| `engine/` | 输入引擎（会话、候选、辅助码、跨进程契约） |
| `ui/` | 通用 Win32 / Direct2D / DirectWrite 控件库 |
| `installer/` | 收集产物、自签名、Inno Setup 打包 |
| `scripts/` | 构建与发布脚本 |
| `docs/fork-release.md` | 版本号方案与发行说明（维护者向） |
| `autotype-test.html` | 模拟输入验证页 |

> 上游已移除 `ui-html/` 与 WebView2：本仓库不再包含任何网页前端。
