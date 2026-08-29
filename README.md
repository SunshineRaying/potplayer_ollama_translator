# PotPlayer Ollama Local Realtime Translator

一个面向 **PotPlayer 实时字幕翻译** 的本地 Ollama 插件方案。

本项目将 PotPlayer 字幕翻译请求直接发送到本机 Ollama 的原生 `/api/chat` 接口，重点优化 **隐私、实时性、翻译稳定性和影视字幕上下文理解**。无需 OpenAI API Key，也无需把字幕发送到云端服务。

> 本项目基于 [Fung-2025/potplayer-translation-openaiapi](https://github.com/Fung-2025/potplayer-translation-openaiapi) 修改与扩展。原项目采用 MIT License。

## 核心特性

- **完全本地运行**：字幕直接发送到 `127.0.0.1` 的 Ollama。
- **Ollama 原生 `/api/chat`**：默认地址为 `http://127.0.0.1:11434/api/chat`。
- **关闭 Thinking**：请求使用 `think: false`，避免 Qwen 等推理模型为简单翻译消耗额外时间。
- **模型预热**：保存模型设置时执行 1-token warm-up，尽量避免第一句字幕承担完整模型加载时间。
- **模型驻留**：`keep_alive: "30m"`，连续观看时减少模型反复加载。
- **上一句字幕上下文**：只保留上一条**原始字幕**作为语境，不把上一条机器译文重新喂给模型，减少错误累积。
- **TranslateGemma 专用 Prompt**：自动识别 `translategemma` 模型并采用更适合翻译任务的提示词。
- **Qwen / 通用 LLM Prompt**：非 TranslateGemma 模型使用简洁的实时字幕翻译 system prompt。
- **低随机性**：默认 `temperature: 0.1`，提高翻译一致性。
- **语言代码规范化**：例如 `zh-CN -> zh-Hans`、`zh-TW -> zh-Hant`。
- **无 API Key**：PotPlayer 登录窗口中的 Password/API Key 字段无需填写。

## 推荐模型

优先从较小模型开始测试实时性，再根据显卡性能提高模型规模。

### TranslateGemma

```powershell
ollama pull translategemma:4b
```

PotPlayer 中填写：

```text
translategemma:4b
```

适合以翻译速度和稳定性为主要目标的场景。

### Qwen

例如：

```powershell
ollama pull qwen3.5:4b
```

PotPlayer 中填写：

```text
qwen3.5:4b
```

适合希望获得更强通用语言理解、口语和上下文处理能力的场景。

> 模型是否流畅主要取决于 GPU、显存、量化版本、字幕长度和模型是否完整驻留在 GPU 中。更大的模型不一定更适合实时字幕。

## 安装

### 1. 安装 Ollama

安装并启动 Ollama，然后确认：

```powershell
ollama list
```

能够正常显示本地模型。

如果需要确认 Ollama 服务：

```powershell
Invoke-RestMethod http://127.0.0.1:11434/api/tags
```

### 2. 下载插件文件

仓库中的主插件：

[`SubtitleTranslate - Ollama Local Realtime.as`](./SubtitleTranslate%20-%20Ollama%20Local%20Realtime.as)

### 3. 复制到 PotPlayer

将 `.as` 文件复制到 PotPlayer 的字幕翻译扩展目录。常见安装路径：

```text
C:\Program Files\DAUM\PotPlayer\Extension\Subtitle\Translate
```

如果你的 PotPlayer 安装在其他位置，请进入对应安装目录下的：

```text
Extension\Subtitle\Translate
```

然后重新启动 PotPlayer。

## PotPlayer 配置

插件设置支持两种填写方式。

### 推荐：只填写模型名

```text
translategemma:4b
```

脚本会自动使用：

```text
http://127.0.0.1:11434/api/chat
```

Password/API Key：

```text
留空
```

### 自定义 Ollama 地址

格式：

```text
模型名&API URL
```

例如：

```text
translategemma:4b&http://127.0.0.1:11434/api/chat
```

如果 Ollama 部署在局域网中的另一台机器，也可以填写对应地址，例如：

```text
qwen3.5:4b&http://192.168.1.100:11434/api/chat
```

> 使用局域网 Ollama 时，请自行确保网络访问权限与 Ollama 监听地址配置正确。

## 实时翻译设计

一次字幕请求的大致流程：

```text
PotPlayer 当前字幕
        │
        ├── 上一条原始字幕（仅作为上下文）
        │
        ▼
Ollama /api/chat
        │
        ├── think = false
        ├── temperature = 0.1
        ├── top_p = 0.9
        ├── num_predict = 256
        ├── num_ctx = 2048
        └── keep_alive = 30m
        │
        ▼
只返回当前字幕译文
        │
        ▼
PotPlayer 显示
```

### 为什么只使用上一条原始字幕？

影视字幕中经常存在：

- 省略主语
- 代词指代
- 人物称谓
- 简短应答
- 俚语
- 上下句语义依赖

完全逐句独立翻译容易丢失语境。

本项目只增加一条上一句原字幕作为轻量上下文，在改善语义理解的同时避免上下文持续增长。

同时，**不会把上一条机器译文作为下一句输入**，从而降低翻译错误连续传播的风险。

## TranslateGemma 与通用模型的 Prompt 策略

脚本会检查模型名是否包含：

```text
translategemma
```

如果是，则使用 TranslateGemma 定向翻译 Prompt。

其他模型，例如 Qwen，则使用更短的实时字幕 system prompt：

```text
Translate only the CURRENT subtitle.
Use previous subtitle only as context.
Preserve meaning, tone, names and concise spoken style.
Output translation only.
```

这样既保留必要约束，又尽量降低 prompt evaluation latency。

## 默认性能参数

当前版本使用：

| 参数 | 默认值 | 目的 |
|---|---:|---|
| `stream` | `false` | 兼容 PotPlayer 当前 HTTP 返回处理方式 |
| `think` | `false` | 关闭不必要的推理 |
| `keep_alive` | `30m` | 减少模型反复装载 |
| `temperature` | `0.1` | 提高翻译稳定性 |
| `top_p` | `0.9` | 保留适度语言自然度 |
| `num_predict` | `256` | 限制字幕输出长度 |
| `num_ctx` | `2048` | 降低实时场景上下文开销 |

## 关于 Streaming

当前版本主动设置：

```json
"stream": false
```

这是为了兼容 PotPlayer 插件的 `HostGetContentHTTP()` 请求/返回模式。

因此当前优化目标是：

> **让整句字幕尽快返回。**

而不是实现逐 token 打字式显示。

## 常见问题

### `model ... not found`

先检查本地模型：

```powershell
ollama list
```

确保 PotPlayer 中填写的模型名称与 `ollama list` 完全一致。

如果模型不存在，先拉取，例如：

```powershell
ollama pull translategemma:4b
```

### `invalid JSON response from Ollama`

优先检查 API URL。

本项目使用的是 Ollama **原生 Chat API**：

```text
http://127.0.0.1:11434/api/chat
```

不要把旧版 OpenAI-compatible 地址：

```text
http://127.0.0.1:11434/v1/chat/completions
```

与当前脚本混用，否则返回结构与脚本解析逻辑不匹配。

### `cannot connect to Ollama`

PowerShell 测试：

```powershell
Invoke-RestMethod http://127.0.0.1:11434/api/tags
```

如果无法返回模型信息，请先确认 Ollama 已启动。

### 第一条字幕明显更慢

通常是模型尚未加载进入内存/显存。

当前插件已经在保存模型配置时进行 warm-up，并使用：

```text
keep_alive = 30m
```

如果仍然很慢，请检查：

- 模型是否过大
- 是否发生 GPU/CPU 混合推理
- 显存是否不足
- Ollama 是否在后台频繁卸载模型

### 翻译速度快，但质量不够

可以按顺序尝试：

1. 保持 4B 模型，先观察上一句上下文效果；
2. 更换同规模的专用翻译模型；
3. 在显存允许时提高模型规模；
4. 针对具体字幕类型优化 Prompt。

## 文件

```text
.
├── README.md
├── LICENSE
└── SubtitleTranslate - Ollama Local Realtime.as
```

## 上游与致谢

本项目是在以下项目基础上进行本地 Ollama 实时字幕方向的修改：

- [Fung-2025/potplayer-translation-openaiapi](https://github.com/Fung-2025/potplayer-translation-openaiapi)

主要改造包括：

- OpenAI-compatible API → Ollama 原生 `/api/chat`
- 模型预热
- `think: false`
- `keep_alive`
- TranslateGemma 专用 Prompt
- Qwen / 通用模型实时字幕 Prompt
- 上一句原始字幕上下文
- 低温度实时翻译参数
- 本地无 API Key 使用方式

感谢原项目提供 PotPlayer 字幕翻译插件基础实现。

## License

本项目基于上游 MIT License 项目修改，并继续以 MIT License 发布。

原项目版权声明与 MIT 许可内容保留在 [`LICENSE`](./LICENSE) 中。

## Disclaimer

本项目仅提供本地字幕翻译技术实现。翻译结果由所使用的本地模型生成，其准确性、完整性和适用性不作保证。请遵守视频、字幕及模型相关的版权、许可和使用条款。
