# JustLing

按 PRD v4 实现的 macOS 原生菜单栏应用，要求 macOS 13 或更高版本及 Swift 命令行工具。

## 构建与运行

```sh
bash macOS/scripts/build.sh
open 'macOS/build/JustLing.app'
```

在菜单栏点击「检查权限 / 打开设置」，允许 JustLing 使用辅助功能。中文拼音由应用本地处理。英文翻译、音标和词句解析通过本机 Ollama 运行 Qwen3.5 4B，模型首次下载需要联网。应用不读取 API Key，也不回退到云端。

在 Apple Silicon Mac 上首次配置本地模型可运行以下命令。

```sh
brew install ollama
brew services start ollama
ollama pull qwen3.5:4b
```

应用固定连接 `127.0.0.1:11434`。登录后 Ollama 自动启动，第一次翻译需要加载模型。若需停止服务，可运行 `brew services stop ollama`，中文拼音仍可使用。

在 macOS 目录运行英文翻译测试。

```sh
swiftc -module-cache-path build/ModuleCache JustLing/LocalTranslation.swift tests/LocalTranslationTests.swift -o build/local-test
build/local-test
```

选中文字松开后显示浮窗；重新按下鼠标取消旧请求，点击外部或 Esc 关闭。暂停时取消请求并隐藏浮窗。浮窗不激活原应用之外的窗口；超长内容可滚动。

## 人工验收

分别在 Safari/Chrome、预览的可选文字 PDF、TextEdit 中选择单词、句子和整段；检查原应用焦点保持、浮窗位置、多屏边缘、Esc、外部点击、暂停恢复、快速重新选词。未通过辅助功能暴露所选文字的应用会跳过，不使用剪贴板。跨应用操作需要本机辅助功能权限。

当前提供命令行构建的 app 包；未生成 Xcode 工程。

## 离线拼音

内置 [phrase-pinyin-data](https://github.com/mozillazg/phrase-pinyin-data) 的基础词库 pinyin.txt（0.20.1，MIT）。构建脚本在本地合并词库和 JustLing/pinyin.json 中的补充词，并将许可证一起打包。更新时替换 JustLing/phrase-pinyin-data 下的词库和许可文件，重新构建并运行测试。

从左到右优先匹配最长词，未匹配的汉字交给 macOS。同一词有多种读音时采用词库第一条，无法保证符合所有语境。

在 macOS 目录运行以下命令检查词库和示例句子。

```sh
python3 scripts/build-pinyin.py
swiftc -module-cache-path build/ModuleCache JustLing/Pinyin.swift tests/PinyinTests.swift -o build/pinyin-test
build/pinyin-test
```
