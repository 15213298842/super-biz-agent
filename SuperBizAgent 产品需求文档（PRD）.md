# 智能OnCall助手 产品需求文档（PRD）

> 版本：v1.0.0

---

## 1. 产品概述

**产品名称**：智能OnCall助手

**一句话定位**：面向运维工程师和SRE团队的Web端智能运维助手，通过自然语言对话实现RAG知识库问答、日志/监控数据查询、Plan-Execute-Replan自动故障诊断，帮助运维人员快速排查问题、缩短故障恢复时间（MTTR）。

**技术栈**：
- 后端：FastAPI + LangChain + LangGraph + ChatQwen（通义千问）
- 向量库：Milvus（Docker部署）
- 前端：原生HTML/CSS/JavaScript（静态页面，Markdown渲染+代码高亮）
- 工具协议：MCP（Model Context Protocol），集成CLS日志服务、Monitor监控服务
- LLM：阿里云DashScope（qwen-max / text-embedding-v4）

**服务端口**：

| 服务               | 端口  | 协议                    |
| ------------------ | ----- | ----------------------- |
| FastAPI主服务      | 9900  | HTTP                    |
| CLS MCP服务        | 8003  | HTTP（streamable-http） |
| Monitor MCP服务    | 8004  | HTTP（streamable-http） |
| Milvus向量库       | 19530 | gRPC                    |
| Prometheus（对接） | 9090  | HTTP                    |

---

## 2. 目标用户与使用场景

### 2.1 用户画像

| 画像           | 角色                   | 特征                                              | 核心诉求                       |
| -------------- | ---------------------- | ------------------------------------------------- | ------------------------------ |
| 一线运维工程师 | 日常值班、处理告警     | 熟悉Linux和基础运维命令，需要在多个系统间切换排查 | 快速查到问题根因，少切系统     |
| SRE/资深运维   | 复杂故障排查、性能优化 | 有深度排障经验，需要聚合多维度数据做决策          | 自动化信息收集，减少重复劳动   |
| 开发人员       | 线上问题自助排查       | 不熟悉运维平台操作，遇到问题不知从哪下手          | 用自然语言提问就能获得排查指引 |

### 2.2 典型使用场景

**场景1：值班OnCall收到告警**
> 凌晨2点，运维工程师小张收到CPU高负载告警通知。他打开SuperBizAgent，点击「AI Ops」按钮。系统自动获取当前活跃告警，制定诊断计划（查监控→查日志→查知识库），一步步执行后输出结构化诊断报告：数据同步服务CPU在10分钟内从10%飙升到95%，结合日志发现是大批量元数据同步任务导致，建议限流处理。小张根据报告快速做出决策。

**场景2：遇到已知问题查知识库**
> 开发小李发现服务响应变慢，但不确定原因。他在对话框输入"服务响应慢怎么排查"，RAG系统从上传的运维知识库中检索到slow_response相关文档，结合AI给出排查步骤：先查CPU/内存指标，再查慢查询日志，最后检查网络连通性。

**场景3：多轮对话深入排查**
> 运维小王先问"系统现在有什么告警"，AI通过Prometheus工具查询到活跃告警。小王接着问"帮我详细分析第一个告警的日志"，AI保持会话上下文，调用CLS日志工具查询相关错误日志，并给出分析结论。

---

## 3. 核心用户动线

### 3.1 主流程：RAG智能对话

```mermaid
flowchart TD
    A[用户打开Web界面] --> B[看到欢迎语+输入框]
    B --> C{选择对话模式}
    C -->|快速模式| D[输入问题并发送]
    C -->|流式模式| D
    D --> E[显示用户消息+等待提示]
    E --> F{后端处理}
    F -->|快速模式| G[一次性返回完整答案]
    F -->|流式模式| H[SSE逐字输出内容]
    G --> I[渲染Markdown答案+代码高亮]
    H --> I
    I --> J{继续对话?}
    J -->|是| D
    J -->|否| K[会话自动保存到历史]
```

### 3.2 异常分支：对话出错处理

```mermaid
flowchart TD
    A[发送消息] --> B{后端是否正常响应?}
    B -->|是| C[正常展示答案]
    B -->|网络错误/HTTP错误| D[显示错误提示消息]
    B -->|LLM调用失败| E[显示具体错误信息]
    B -->|MCP工具连接失败| F[降级为纯对话模式<br>提示工具不可用]
    D --> G[用户可重试发送]
    E --> G
    F --> H[提示:仅使用本地工具和知识库]
```

### 3.3 AIOps自动诊断流程

```mermaid
flowchart TD
    A[点击AI Ops按钮] --> B[显示加载遮罩:智能运维分析中]
    B --> C[Planner: 自动获取告警+查询知识库经验]
    C --> D[生成4-6步诊断计划]
    D --> E[Executor: 逐步执行计划]
    E --> F[调用MCP工具:查日志/查监控]
    F --> G{Replanner评估}
    G -->|需要更多信息| E
    G -->|信息充分| H[生成结构化Markdown诊断报告]
    H --> I[关闭遮罩+展示报告]
```

---

## 4. 功能清单

```
SuperBizAgent 智能OnCall助手
├── 🔴 智能对话模块（核心，MVP必须有）
│   ├── 🔴 快速对话（一次性返回）
│   ├── 🔴 流式对话（SSE实时输出）
│   ├── 🔴 多轮会话上下文保持（记忆最近3轮）
│   ├── 🔴 Markdown渲染+代码高亮
│   └── 🟡 消息历史自动修剪（超过7条裁剪）
├── 🔴 会话管理模块（核心，MVP必须有）
│   ├── 🔴 新建对话
│   ├── 🔴 本地历史对话列表（localStorage，最多50条）
│   ├── 🔴 加载历史对话（优先从后端拉取）
│   └── 🔴 删除/清空历史对话
├── 🔴 RAG知识库模块（核心，MVP必须有）
│   ├── 🔴 文档上传（.txt/.md，单文件≤10MB）
│   ├── 🔴 文档自动分块（chunk_size=800, overlap=100）
│   ├── 🔴 向量索引自动创建（DashScope embedding→Milvus）
│   ├── 🔴 文件覆盖更新（同名文件自动重新索引）
│   └── 🟡 目录批量索引（POST /api/index_directory）
├── 🔴 AIOps智能诊断模块（核心，MVP必须有）
│   ├── 🔴 一键启动自动诊断
│   ├── 🔴 Plan-Execute-Replan工作流（LangGraph）
│   ├── 🔴 Prometheus告警自动获取
│   ├── 🔴 诊断过程流式展示（状态→计划→步骤→报告）
│   └── 🔴 结构化Markdown诊断报告输出
├── 🔴 MCP工具集成模块（核心，MVP必须有）
│   ├── 🔴 CLS日志查询服务（端口8003）
│   │   ├── 获取当前时间戳
│   │   ├── 按地区名称查地区代码
│   │   ├── 按主题名查主题信息
│   │   ├── 按服务名搜索日志主题（模糊/精确）
│   │   └── 按时间范围搜索日志
│   ├── 🔴 Monitor监控服务（端口8004）
│   │   ├── CPU使用率查询（1m/5m/1h粒度）
│   │   └── 内存使用率查询（1m/5m/1h粒度）
│   ├── 🔴 本地内置工具
│   │   ├── 知识库检索（retrieve_knowledge）
│   │   ├── 获取当前时间
│   │   └── Prometheus告警查询
│   └── 🟡 工具调用自动重试（3次指数退避）
├── 🟡 Web界面模块（重要，MVP已有）
│   ├── 🔴 左侧会话历史侧边栏
│   ├── 🔴 居中欢迎页（首次进入）
│   ├── 🔴 对话输入框+模式切换（快速/流式）
│   ├── 🔴 工具菜单（上传文件入口）
│   ├── 🔴 AI Ops快捷按钮
│   ├── 🔴 通知提示（成功/警告/错误/信息）
│   └── 🟡 加载遮罩层（AI Ops诊断中）
└── ⚪ 未来规划（暂不实现）
    ├── ⚪ 用户登录与权限管理
    ├── ⚪ PDF/Word/HTML文档格式支持
    ├── ⚪ 诊断报告导出/分享（飞书/钉钉/复制）
    ├── ⚪ 针对特定服务/告警的定向诊断
    ├── ⚪ 对话历史持久化到数据库（跨设备）
    ├── ⚪ 故障自愈（自动执行修复操作）
    └── ⚪ 移动端适配
```

---

## 4.1 关键页面布局线框图

**主对话页面**（用户停留时间最长、核心交互发生地）：

![image-20260627162902630](C:\Users\wangjing\AppData\Roaming\Typora\typora-user-images\image-20260627162902630.png)

**布局说明**：

- **顶部**：无全局导航栏，AI Ops按钮固定在主内容区右上角（悬浮样式，带层叠图标）
- **左侧边栏**（约260px宽）：品牌标题「智能OnCall助手」+ 新建对话按钮（带+号图标）+ 「近期对话」分区 + 历史对话列表（每项含标题和×删除按钮）
- **主内容区**：
  - 无消息时：欢迎语「你好！我是智能Oncall小助手」垂直居中显示（centered状态，输入框也居中）
  - 有消息时：消息列表从顶部开始排列，AI消息带头像（星形图标），用户消息靠右气泡
  - 底部固定：输入框区域，左侧工具按钮（⋯三点图标，点击弹出菜单：上传文件），中间模式选择器（「快速」/「流式」下拉切换，流式为普通模式，快速标注「新」标签），右侧发送按钮（纸飞机圆形图标）
- **覆盖层**：AI Ops诊断时显示全屏半透明加载遮罩（居中旋转图标+"智能运维分析中，请稍候..."+"后端正在处理，请耐心等待"）
- **通知**：右上角浮层通知（蓝色info/绿色success/黄色warning/红色error），3秒自动消失，带滑入滑出动画
- **隐藏文件输入**：`<input type="file" accept=".txt,.md,.markdown">` 隐藏元素，由工具菜单触发

---

## 5. 功能详细描述

### 5.1 快速对话（一次性返回）

**功能描述**：用户输入问题后，后端调用RAG Agent（LangGraph create_agent）处理，等待完整答案生成后一次性返回JSON响应，前端Markdown渲染展示结果。适合不需要实时看到输出过程的简单问答场景。

**触发条件**：用户在「快速」模式下输入问题并按Enter键或点击发送按钮。

**API接口**：`POST /api/chat`
- 请求体：
```json
{
  "Id": "session_xxx_yyy",
  "Question": "用户问题文本"
}
```
- 响应体（成功）：
```json
{
  "code": 200,
  "message": "success",
  "data": {
    "success": true,
    "answer": "AI回答内容（Markdown格式）",
    "errorMessage": null
  }
}
```
- 响应体（失败）：
```json
{
  "code": 500,
  "message": "error",
  "data": {
    "success": false,
    "answer": null,
    "errorMessage": "具体错误信息"
  }
}
```

**后端处理逻辑**：
1. RAG Agent初始化（首次调用时）：加载本地工具（retrieve_knowledge/get_current_time/query_prometheus_alerts）+ 连接MCP服务器加载远程工具，带重试拦截器
2. 构建消息列表：SystemMessage（系统提示词）+ HumanMessage（用户问题）
3. Agent.ainvoke()同步调用，thread_id=session_id用于会话记忆
4. MemorySaver自动保存会话状态，消息历史超过7条时自动修剪（保留SystemMessage + 最近6条）
5. 提取最后一条AIMessage的content作为answer返回

**交互细节**：

| 场景         | 交互处理方式                                                 |
| ------------ | ------------------------------------------------------------ |
| 操作反馈     | 发送后立即在AI消息位置显示"正在思考..."+旋转图标（loading-spinner-icon），移除欢迎语，取消居中布局 |
| 空输入       | 输入框为空时点击/回车发送，右上角黄色toast提示"请输入消息内容"，不发请求 |
| 危险操作确认 | 无（对话发送无不可逆操作）                                   |
| 空状态引导   | 首次进入页面显示欢迎语居中，引导用户输入第一个问题           |
| 操作失败引导 | 请求异常时移除加载提示，在消息区显示"抱歉，发送消息时出现错误：{message}"，红色toast提示 |
| 重复点击防护 | isStreaming=true时发送按钮disabled、输入框disabled，模式切换按钮可响应但toast警告 |
| 消息长度限制 | 输入框maxlength=1000字符                                     |

![image-20260625204704482](C:\Users\wangjing\AppData\Roaming\Typora\typora-user-images\image-20260625204704482.png)

**状态清单**：

| 状态   | 触发条件                             | UI表现                                                       | 用户可执行操作                                         |
| ------ | ------------------------------------ | ------------------------------------------------------------ | ------------------------------------------------------ |
| 空闲   | 页面加载完成无对话                   | 欢迎语垂直居中，输入框可用，历史列表显示                     | 输入问题、切换模式、上传文件、点击AI Ops、点击历史对话 |
| 加载中 | 用户发送消息后到收到响应前           | AI消息位置显示"正在思考..."+旋转图标，发送按钮/输入框禁用    | 不可操作（等待响应）                                   |
| 成功   | HTTP 200且data.success=true          | 移除加载消息，Markdown渲染答案，代码块highlight.js高亮，自动滚动到底部 | 继续提问、新建对话、切换模式                           |
| 失败   | HTTP错误/网络异常/data.success=false | 移除加载消息，显示错误内容toast红色提示                      | 修改问题重试                                           |
| 空回答 | 接口成功但answer为空                 | 显示"（无回复内容）"兜底文本                                 | 继续提问                                               |

**边界条件**：
- 内容为空（用户输入空字符串）：前端校验，不发请求，toast警告
- 内容超长（>1000字符）：输入框maxlength限制，无法输入
- 网络异常或请求超时：fetch抛异常，catch块中显示错误消息，isStreaming重置
- 无权限：当前无认证，所有来源均允许（CORS: allow_origins=["*"]）
- 并发操作：同一浏览器同一时间只允许一个请求（isStreaming锁），多标签页共享后端会话（sessionId由前端生成）
- 数据格式不符：后端Pydantic模型校验请求体，字段不符返回422错误
- MCP工具不可用：启动时MCP连接失败仅warning日志，降级为仅本地工具可用，不影响对话功能
- LLM返回空：前端显示"（无回复内容）"兜底

**数据规范（请求/响应）**：

| 字段名       | 数据类型    | 长度/大小限制 | 是否必填 | 默认值   | 格式要求                      | 校验规则           |
| ------------ | ----------- | ------------- | -------- | -------- | ----------------------------- | ------------------ |
| Id           | string      | ≤100字符      | 是       | 前端生成 | session_{random9}_{timestamp} | 非空字符串         |
| Question     | string      | ≤1000字符     | 是       | 无       | 纯文本                        | 非空，trim后长度>0 |
| code         | int         | -             | 是       | -        | 200成功/500失败               | HTTP状态码语义     |
| answer       | string/null | 无限制        | 是       | null     | Markdown文本                  | 成功时非空字符串   |
| errorMessage | string/null | 无限制        | 否       | null     | 纯文本                        | 失败时非空字符串   |

---

### 5.2 流式对话（SSE实时输出）

**功能描述**：用户输入问题后，后端以SSE（Server-Sent Events）方式逐块（token粒度）返回文本内容，前端实时追加并渲染Markdown，用户可看到AI逐字"打字"效果，体验更流畅。适合长回答和需要实时感知进度的场景。

**触发条件**：用户在「流式」模式下发送消息。

**API接口**：`POST /api/chat_stream`
- 请求体：同快速对话
- Content-Type：text/event-stream
- SSE事件格式（统一event: message）：

| type字段         | 含义                       | data结构                 |
| ---------------- | -------------------------- | ------------------------ |
| `content`        | 文本内容块                 | `string`——追加的文本片段 |
| `tool_call`      | 工具调用状态（预留）       | `{tool, status, input}`  |
| `search_results` | 检索结果（预留，前端忽略） | 检索结果数据             |
| `debug`          | 调试信息（前端可忽略）     | `{node, message_type}`   |
| `done`           | 流结束标记                 | `{answer, tool_calls}`   |
| `error`          | 错误信息                   | `string`——错误描述       |

**SSE解析规范**：
- 逐行读取response.body（ReadableStream），TextDecoder解码
- 按`\n`分割行，兼容`event: message`和`event:message`（冒号后空格可选）
- 兼容`data: {...}`和`data:{...}`（冒号后空格可选）
- 兼容旧版结束标记`data: [DONE]`
- 单行JSON解析失败时降级为纯文本追加（不中断流）
- 空行（分隔事件）跳过

**交互细节**：

| 场景     | 交互处理方式                                                 |
| -------- | ------------------------------------------------------------ |
| 流式输出 | 每收到content块立即fullResponse+=content，重新渲染Markdown，调用scrollToBottom() |
| 首次输出 | 创建空AI消息元素（带头像、streaming类名），内容区逐步填充    |
| 实时渲染 | 每次追加后innerHTML=marked.parse(fullResponse)，querySelectorAll('pre code')高亮 |
| 流结束   | 收到done/[DONE]/reader done时，移除streaming类，最终一次完整渲染，保存到历史 |
| 流错误   | 收到error事件，显示"错误: {data}"，停止读取，releaseLock     |

![image-20260625204626716](C:\Users\wangjing\AppData\Roaming\Typora\typora-user-images\image-20260625204626716.png)

**状态清单**：

| 状态       | 触发条件               | UI表现                              | 用户可执行操作 |
| ---------- | ---------------------- | ----------------------------------- | -------------- |
| 流式输出中 | 首次content到done之前  | 内容逐字追加，AI消息有streaming样式 | 不可发送新消息 |
| 流式完成   | 收到done/流结束        | 最终完整Markdown渲染，正常样式      | 继续对话       |
| 流式出错   | 收到error事件/网络中断 | 消息区显示错误文本                  | 重试           |

---

### 5.3 会话历史管理

**功能描述**：自动保存对话历史到前端localStorage和后端MemorySaver，支持新建对话、查看左侧历史列表、点击加载历史对话、删除历史对话。

**数据存储**：
- 后端：LangGraph MemorySaver（进程内存，服务重启后丢失）
- 前端：localStorage，key=`chatHistories`，value=JSON数组，最多50条

**API接口**：
- `GET /api/chat/session/{session_id}`：获取会话历史
- `POST /api/chat/clear`：清空指定会话

**交互细节**：

| 场景             | 交互处理方式                                                 |
| ---------------- | ------------------------------------------------------------ |
| 新建对话         | 点击左侧「+新建对话」按钮（带+号SVG图标），若当前有未保存内容则先保存；清空消息区、currentChatHistory=[]、生成新sessionId（session_{random9}_{Date.now()}）、重置模式为快速、重新居中 |
| 对话进行中新建   | isStreaming=true时禁止新建，黄色toast"请等待当前对话完成后再新建对话" |
| 历史列表渲染     | 左侧边栏显示，标题取第一条用户消息前30字符（超长截+...），无消息时显示"新对话"；最新对话在列表顶部(unshift)；每项含标题和×删除按钮 |
| 历史列表数量限制 | 超过50条时slice(0,50)截断最旧记录                            |
| 加载历史对话     | 点击历史项，优先fetch GET /api/chat/session/{id}拉取后端历史（格式：{role, content, timestamp}），后端返回空则使用localStorage缓存；加载后标记isCurrentChatFromHistory=true |
| 删除历史对话     | 点击×按钮，POST /api/chat/clear（body: {session_id}），成功后从localStorage过滤掉该条，重新渲染列表；若删除的是当前对话则清空消息区+生成新sessionId |
| 自动保存时机     | (1)点击新建对话时保存当前对话；(2)消息发送完成后，若是从历史加载的则update，否则saveCurrentChat；(3)流式完成handleStreamComplete中追加AI消息后update |
| 后端历史加载失败 | fetch异常或response非ok时，降级使用localStorage中缓存的消息记录，console.warn警告 |
| 删除成功反馈     | 绿色toast"会话已清空"                                        |

![image-20260625204603425](C:\Users\wangjing\AppData\Roaming\Typora\typora-user-images\image-20260625204603425.png)

**后端会话历史API响应**（GET /api/chat/session/{id}）：

```json
{
  "session_id": "session_xxx",
  "message_count": 4,
  "history": [
    {"role": "user", "content": "你好", "timestamp": "2026-06-24T10:00:00"},
    {"role": "assistant", "content": "你好！...", "timestamp": "2026-06-24T10:00:05"}
  ]
}
```

**消息修剪策略**（后端自动执行）：
- 保留第一条SystemMessage（系统提示词，不裁剪）
- 消息总数≤7时不修剪
- 超过7条时，保留最近6条（偶数）或7条（奇数）消息
- 使用RemoveMessage(id=REMOVE_ALL_MESSAGES)批量替换，保证上下文窗口不溢出

**localStorage数据结构**：
```json
[
  {
    "id": "session_xxx_1234567890",
    "title": "CPU使用率高怎么排查...",
    "messages": [
      {"type": "user", "content": "问题文本", "timestamp": "ISO格式"},
      {"type": "assistant", "content": "回答文本", "timestamp": "ISO格式"}
    ],
    "createdAt": "2026-06-24T10:00:00.000Z",
    "updatedAt": "2026-06-24T10:05:00.000Z"
  }
]
```

---

### 5.4 知识库文档上传

**功能描述**：用户可通过输入框左侧的工具菜单（⋯→上传文件）上传.txt或.md格式的运维文档，系统自动进行文本清洗、分块（chunk）、向量化（embedding），存入Milvus向量库集合。后续对话时，Agent会自动调用retrieve_knowledge工具检索相关文档片段注入LLM上下文，实现基于私有知识库的问答。

**API接口**：`POST /api/upload`（multipart/form-data）
- 请求字段：`file`（UploadFile类型）
- 响应体（成功）：
```json
{
  "code": 200,
  "message": "success",
  "data": {
    "filename": "example.md",
    "file_path": "uploads\\example.md",
    "size": 12345
  }
}
```

**文档处理流水线**：
1. **文件校验**：文件名非空→扩展名白名单（txt/md）→文件大小≤10MB（后端）/50MB（前端双重校验）
2. **文件存储**：保存到`./uploads/`目录，文件名规范化（空格→下划线，特殊字符\ / : * ? " < > |替换为_）；同名文件先unlink旧文件再写入（覆盖更新语义）
3. **文本分块**：调用document_splitter_service，使用递归字符分割器，chunk_max_size=800字符，chunk_overlap=100字符（保证上下文连贯）
4. **向量化**：调用vector_embedding_service，使用DashScope text-embedding-v4模型生成1024维向量
5. **索引存储**：调用vector_index_service写入Milvus集合，集合名由vector_store_manager管理
6. **批量索引接口**：`POST /api/index_directory?directory_path=xxx`可批量索引目录下所有文件

**预置知识库**：`aiops-docs/`目录下预置5个典型故障处理文档，通过启动脚本自动上传索引：
- [cpu_high_usage.md](file:///g:/3.super_biz_agent_py-release-2026-05-17/super_biz_agent_py-release-2026-05-17/aiops-docs/cpu_high_usage.md)：CPU高使用率排查
- [memory_high_usage.md](file:///g:/3.super_biz_agent_py-release-2026-05-17/super_biz_agent_py-release-2026-05-17/aiops-docs/memory_high_usage.md)：内存高使用率排查
- [disk_high_usage.md](file:///g:/3.super_biz_agent_py-release-2026-05-17/super_biz_agent_py-release-2026-05-17/aiops-docs/disk_high_usage.md)：磁盘高使用率排查
- [service_unavailable.md](file:///g:/3.super_biz_agent_py-release-2026-05-17/super_biz_agent_py-release-2026-05-17/aiops-docs/service_unavailable.md)：服务不可用排查
- [slow_response.md](file:///g:/3.super_biz_agent_py-release-2026-05-17/super_biz_agent_py-release-2026-05-17/aiops-docs/slow_response.md)：响应慢排查

**交互细节**：

| 场景             | 交互处理方式                                                 |
| ---------------- | ------------------------------------------------------------ |
| 文件选择入口     | 点击输入框左侧⋯（三点图标），弹出工具菜单，点击「上传文件」（带回形针图标），触发隐藏的`<input type="file">`点击 |
| 菜单关闭         | 点击菜单项后自动关闭；点击页面其他区域也关闭（事件委托）     |
| 格式校验（前端） | 文件名转小写，检查是否以.txt/.md/.markdown结尾，不符合则红色toast"只支持上传 TXT 或 Markdown (.md) 格式的文件"，清空fileInput |
| 大小校验（前端） | file.size > 50*1024*1024时红色toast"文件大小不能超过50MB"    |
| 上传中状态       | isStreaming=true锁定界面，输入框/发送按钮禁用，工具菜单关闭  |
| 上传成功         | 在对话区追加一条AI消息："{filename} 上传到知识库成功"，绿色toast不单独弹出（消息本身即为反馈） |
| 索引失败降级     | 文件已保存但向量索引创建失败时，后端记录error日志，不回滚文件，前端仍显示上传成功（索引失败对用户透明，仅影响后续检索效果） |
| 上传失败         | HTTP错误或网络异常时，红色toast"文件上传失败: {message}"，清空fileInput |
| 重置             | finally块中清空fileInput.value、isStreaming=false、恢复UI    |

**RAG系统提示词：**

你是一个专业的AI助手，能够使用多种工具来帮助用户解决问题。

工作原则:
1. 理解用户需求，选择合适的工具来完成任务
2. 当需要获取实时信息或专业知识时，主动使用相关工具
3. 基于工具返回的结果提供准确、专业的回答
4. 如果工具无法提供足够信息，请诚实地告知用户

回答要求:
- 保持友好、专业的语气
- 回答简洁明了，重点突出
- 基于事实，不编造信息
- 如有不确定的地方，明确说明

请根据用户的问题，灵活使用可用工具，提供高质量的帮助。

![image-20260625204516387](C:\Users\wangjing\AppData\Roaming\Typora\typora-user-images\image-20260625204516387.png)

![image-20260625204943187](C:\Users\wangjing\AppData\Roaming\Typora\typora-user-images\image-20260625204943187.png)

**支持的文件类型规范**：

| 内容类型 | 扩展名         | MIME类型                       | 大小限制     | 特殊处理                                   |
| -------- | -------------- | ------------------------------ | ------------ | ------------------------------------------ |
| 纯文本   | .txt           | text/plain                     | 10MB（后端） | UTF-8编码读取，直接分块                    |
| Markdown | .md, .markdown | text/markdown, text/x-markdown | 10MB（后端） | 保留Markdown结构分块，标题作为语义边界参考 |

**边界条件**：
- 文件名为空：HTTP 400 "文件名不能为空"
- 扩展名不在白名单：HTTP 400 "不支持的文件格式，仅支持: txt, md"
- 文件超过大小限制：前端50MB拦截，后端10MB拦截（HTTP 400）
- 网络中断上传：前端catch错误，toast提示
- Milvus连接失败：后端启动时连接失败会阻止服务启动（lifespan中connect()抛异常）；索引时Milvus异常记录error日志但不影响上传响应
- 并发上传：前端isStreaming锁防止并发；后端FastAPI异步处理，文件写入独立路径

---

### 5.5 AIOps智能故障诊断

**功能描述**：点击右上角「AI Ops」悬浮按钮（层叠菱形图标+"AI Ops"文字），系统自动触发Plan-Execute-Replan三阶段诊断工作流。Planner先检索知识库经验文档+获取可用工具列表，LLM基于经验和工具生成4-6步结构化诊断计划；Executor按顺序逐个执行步骤，调用MCP工具（日志/监控/Prometheus告警）收集真实数据；Replanner评估已收集的信息决定继续执行剩余步骤还是生成最终报告；最终输出严格遵循固定Markdown模板的结构化诊断报告。整个过程通过SSE流式推送到前端，实时展示进度。

**触发条件**：点击主内容区右上角的AI Ops按钮。

**API接口**：`POST /api/aiops`
- 请求体：
```json
{
  "session_id": "session_xxx"
}
```
- SSE事件类型（统一event: message）：

| type            | stage                      | UI展示内容              | 关键字段                               |
| --------------- | -------------------------- | ----------------------- | -------------------------------------- |
| `status`        | planner/executor/replanner | ⏳ {message}             | message                                |
| `plan`          | plan_created               | 📋 执行计划\n{message}\n | message, plan（步骤数组）              |
| `step_complete` | step_executed              | ✅ {message}             | message, current_step, remaining_steps |
| `report`        | final_report               | 🎯 诊断报告\n\n{report}  | message, report（完整Markdown）        |
| `complete`      | diagnosis_complete         | （标记结束，关闭遮罩）  | diagnosis.report                       |
| `error`         | error/exception            | 错误信息显示            | message                                |

**Plan-Execute-Replan工作流图（LangGraph StateGraph）**：

```
[START] → [Planner] → [Executor] → [Replanner] → {条件路由}
                                              ├─ plan非空且无response → [Executor]（循环）
                                              └─ response非空 或 plan为空 → [END]
```

| 节点      | 职责         | 关键逻辑                                                     |
| --------- | ------------ | ------------------------------------------------------------ |
| Planner   | 制定计划     | (1)retrieve_knowledge查询知识库获取经验文档→(2)get_mcp_client().get_tools()获取所有可用工具（本地+MCP）→(3)format_tools_description生成工具描述文本→(4)ChatQwen（temperature=0，确定性输出）with_structured_output(Plan)生成List[str] steps |
| Executor  | 执行当前步骤 | 取plan[0]作为当前步骤，创建agent（绑定所有工具）执行该步骤，结果追加到past_steps，从plan中移除已执行步骤 |
| Replanner | 评估决策     | 将执行历史和结果传入LLM，判断：若信息充分则生成response（最终报告）；若需要更多信息则更新plan（可能增减步骤）；通过PlanExecute Response结构体的response字段是否为空来路由 |

**Planner系统提示词：**

作为一个专家级别的规划者，你需要将复杂的任务分解为可执行的步骤。

可用工具列表（用于制定计划时参考）：

{tools_description}

注意：你的职责是制定计划，实际的工具调用由 Executor 负责执行。

{experience_context}

对于给定的任务，请创建一个简单的、逐步的计划来完成它。计划应该：
- 将任务分解为逻辑上独立的步骤
- 每个步骤应该明确使用哪些工具(如果需要工具的话)来获取信息, 最好能同时提供工具执行所需要的参数
- 步骤之间应该有清晰的依赖关系
- 步骤描述要具体、可操作
- **如果有相关经验文档，请参考其中的方法和步骤制定计划**

示例输入："分析当前系统的性能问题"
示例输出（假设有对应工具）：
步骤1: 使用 get_metrics 工具收集系统的 CPU 和内存使用情况
步骤2: 使用 query_logs 工具检查最近的错误日志
步骤3: 使用 query_database 工具分析慢查询日志
步骤4: 综合以上信息生成性能分析报告

**Executor系统提示词：**

你是一个能力强大的助手，负责执行具体的任务步骤。

你可以使用各种工具来完成任务。对于每个步骤：
1. 理解步骤的目标
2. 选择合适的工具，如果已经指定了工具，则使用指定的工具
3. 调用工具获取信息
4. 返回执行结果

注意：
- 如果工具调用失败，请说明失败原因
- 不要编造数据，只返回实际获取的信息
- 执行结果要清晰、准确
- 专注于当前步骤，不要考虑其他任务

**Replanner系统提示词：**

作为一个重新规划专家，你需要根据已执行的步骤决定下一步行动。

可用工具列表（用于制定计划时参考）：

{tools_description}

注意：你的职责是制定或调整计划，实际的工具调用由 Executor 负责执行。

你有三个选择（按优先级排序）：

**1. 'respond' - 信息充足，立即生成最终响应** 【最高优先级】
   - 使用场景：当前信息已经足够回答用户问题
   - 决策标准：
     * 已执行步骤 >= 3 且获取了关键信息
     * 或者已执行步骤 >= 5（无论结果如何）
     * 或者当前信息完全满足任务需求
   - ⚠️ 不要等到"完美"才响应，"足够好"就应该立即 respond

**2. 'continue' - 当前计划合理，继续执行** 【次优先级】
   - 使用场景：剩余计划合理且必要
   - 决策标准：剩余步骤确实能提供关键信息
   - ⚠️ 如果剩余步骤不是"必需"的，应选择 respond

**3. 'replan' - 当前计划有严重问题** 【最低优先级，谨慎使用】
   - 使用场景：原计划明显错误或遗漏关键步骤
   - ⚠️ **严格限制**：
     * 新步骤数量必须 <= 当前剩余步骤数
     * 优先简化计划，不要添加不必要的步骤
     * 总步骤数已执行 >= 5 次时，禁止 replan，只能 respond

评估标准：
- 当前信息是否已经足够解决用户问题？【最关键】
- 已执行步骤是否成功获取了核心信息？
- 剩余步骤是否真的"必需"？
- 已执行步骤数是否过多（>= 5）？如果是，立即 respond

**决策优先级口诀：** 
"优先结束 > 保持不变 > 调整计划"
"信息足够就响应，不要追求完美"

**诊断报告固定格式**（由System Prompt严格约束LLM输出，纯Markdown，不包含JSON）：

```markdown
# 告警分析报告

---

## 📋 活跃告警清单

| 告警名称 | 级别 | 目标服务 | 首次触发时间 | 最新触发时间 | 状态 |
|---------|------|----------|-------------|-------------|------|
| [告警1名称] | [级别] | [服务名] | [时间] | [时间] | 活跃 |

---

## 🔍 告警根因分析1 - [告警名称]

### 告警详情
- **告警级别**: [级别]
- **受影响服务**: [服务名]
- **持续时间**: [X分钟]

### 症状描述
[根据监控指标描述症状]

### 日志证据
[引用查询到的关键日志]

### 根因结论
[基于证据得出的根本原因]

---

## 🛠️ 处理方案执行1 - [告警名称]

### 已执行的排查步骤
1. [步骤1]
2. [步骤2]

### 处理建议
[给出具体的处理建议]

### 预期效果
[说明预期的效果]

---

## 📊 结论

### 整体评估
[总结所有告警的整体情况]

### 关键发现
- [发现1]
- [发现2]

### 后续建议
1. [建议1]
2. [建议2]

### 风险评估
[评估当前风险等级和影响范围]
```

![image-20260625204401692](C:\Users\wangjing\AppData\Roaming\Typora\typora-user-images\image-20260625204401692.png)

**System Prompt关键约束**：

- 最终输出必须是纯Markdown文本，不包含JSON结构
- 所有内容必须基于工具查询的真实数据，严禁编造
- 如果某个步骤失败，在结论中如实说明，不要跳过

**交互细节**：

| 场景         | 交互处理方式                                                 |
| ------------ | ------------------------------------------------------------ |
| 启动诊断     | 点击AI Ops按钮后：(1)显示全屏半透明加载遮罩（loadingOverlay，居中旋转spinner+"智能运维分析中，请稍候..."+"后端正在处理，请耐心等待"）；(2)在对话区创建AI消息开始流式展示诊断过程 |
| 诊断进行中   | 逐事件处理：status→追加⏳状态行；plan→追加📋计划标题+步骤列表；step_complete→追加✅完成进度(x/y)；report→追加🎯报告标题+完整Markdown报告；每次追加后重新渲染Markdown+滚动到底部 |
| 诊断完成     | 收到complete事件→关闭加载遮罩（loadingOverlay隐藏）→最终Markdown渲染 |
| 诊断异常     | 收到error事件→关闭遮罩→消息区显示错误信息→红色toast提示      |
| 诊断期间防护 | isStreaming=true，输入框/发送按钮/新建对话均禁用             |
| 空告警场景   | 若Prometheus查询无活跃告警，LLM应在报告中如实说明"当前系统无活跃告警"，不编造告警 |

**PlanExecute状态定义**（LangGraph状态）：
```python
class PlanExecuteState(TypedDict):
    input: str           # 用户任务描述（AIOps固定为诊断任务prompt）
    plan: List[str]      # 待执行步骤列表
    past_steps: List[Tuple[str, str]]  # 已执行步骤 (步骤描述, 执行结果)
    response: str        # 最终响应（为空时继续执行，非空时结束）
```

**边界条件**：
- MCP服务未启动：MCP工具加载失败，Planner退化为仅使用本地工具（retrieve_knowledge + get_current_time + query_prometheus_alerts），诊断仍可执行但无法获取实时日志和监控指标
- Prometheus不可用：query_prometheus_alerts工具调用失败，在past_steps中记录错误，Replanner根据错误信息生成说明性报告
- Planner生成计划失败：catch异常返回默认3步计划（收集信息→分析数据→生成报告）
- LLM生成报告为空：Replanner判断plan为空时即使response为空也结束循环，最终response为空时前端显示诊断完成但无内容
- 诊断超时：无前端超时机制，依赖SSE连接自然断开；后端LLM调用有HTTP默认超时
- 并发诊断：前端isStreaming锁防止同一浏览器并发；后端MemorySaver按thread_id隔离，多用户互不影响

---

### 5.6 MCP工具集成

**功能描述**：通过MCP（Model Context Protocol）协议接入外部工具服务，Agent可以自动选择并调用这些工具获取实时运维数据。系统采用MultiServerMCPClient统一管理多MCP服务器连接，工具以LangChain BaseTool形式注册到Agent，LLM根据用户问题自主决定调用哪些工具、传什么参数。

**MCP服务配置**（通过环境变量/.env配置）：

| 服务名              | transport       | 默认URL                   | 启动命令                               |
| ------------------- | --------------- | ------------------------- | -------------------------------------- |
| CLS（日志服务）     | streamable-http | http://localhost:8003/mcp | `python mcp_servers/cls_server.py`     |
| Monitor（监控服务） | streamable-http | http://localhost:8004/mcp | `python mcp_servers/monitor_server.py` |

**CLS日志服务工具清单**（FastMCP，端口8003）：

| 工具名                       | 功能                             | 关键参数                                               | 返回内容                                                     |
| ---------------------------- | -------------------------------- | ------------------------------------------------------ | ------------------------------------------------------------ |
| get_current_timestamp        | 获取当前毫秒时间戳               | 无                                                     | int（如1708012345000）                                       |
| get_region_code_by_name      | 根据地区名称查地区代码           | region_name: str                                       | {region_code, region_name, available}                        |
| get_topic_info_by_name       | 根据主题名查主题信息             | topic_name, region_code?                               | {topic_id, topic_name, service_name, region_code, log_count} |
| search_topic_by_service_name | 按服务名搜索日志主题（支持模糊） | service_name, region_code?, fuzzy?                     | {total, topics:[{topic_id, ...}], query}                     |
| search_log                   | 按时间范围搜索日志               | topic_id, start_time(ms), end_time(ms), query?, limit? | {total, logs:[{timestamp, level, message}], took_ms}         |

**Monitor监控服务工具清单**（FastMCP，端口8004）：

| 工具名               | 功能           | 关键参数                                        | 返回内容                                                     |
| -------------------- | -------------- | ----------------------------------------------- | ------------------------------------------------------------ |
| query_cpu_metrics    | 查询CPU使用率  | service_name, start_time?, end_time?, interval? | {data_points:[{timestamp, value}], statistics:{avg,max,min,p95}, alert_info} |
| query_memory_metrics | 查询内存使用率 | service_name, start_time?, end_time?, interval? | {data_points:[{timestamp,value,used_gb,total_gb}], statistics, alert_info} |

**本地内置工具清单**：

| 工具名                  | 功能                     | 来源                                                         |
| ----------------------- | ------------------------ | ------------------------------------------------------------ |
| retrieve_knowledge      | 向量相似度检索知识库文档 | [knowledge_tool.py](file:///g:/3.super_biz_agent_py-release-2026-05-17/super_biz_agent_py-release-2026-05-17/app/tools/knowledge_tool.py) |
| get_current_time        | 获取当前日期时间         | [time_tool.py](file:///g:/3.super_biz_agent_py-release-2026-05-17/super_biz_agent_py-release-2026-05-17/app/tools/time_tool.py) |
| query_prometheus_alerts | 查询Prometheus活跃告警   | [query_metrics_alerts.py](file:///g:/3.super_biz_agent_py-release-2026-05-17/super_biz_agent_py-release-2026-05-17/app/tools/query_metrics_alerts.py) |

**可靠性机制**：
- **MCP客户端单例**：全局`_mcp_client`单例模式（通过get_mcp_client()获取），避免重复建立连接
- **工具调用重试拦截器**：retry_interceptor实现指数退避重试——最多3次，初始延迟1秒，每次翻倍（1s→2s→4s）；所有重试失败后返回CallToolResult(isError=True)而非抛出异常，不中断Agent流程
- **安全加载**：load_mcp_tools_safe()捕获MCP连接异常，返回空工具列表+错误信息字符串，主流程降级使用本地工具继续运行
- **transport配置智能建议**：suggest_mcp_transport()检测URL与transport配置不匹配时（如URL含/sse/但用streamable-http），启动时输出warning日志建议修正，但不自动改写配置
- **工具调用日志**：log_tool_call装饰器记录每次工具调用的方法名、参数、返回摘要、耗时，便于调试

**配置校验与提示**：
- URL含`/sse`但transport为streamable-http → 建议改为sse（适用于腾讯云托管MCP）
- URL含`/mcp`但transport为sse → 建议改为streamable-http（适用于本地FastMCP服务）

**注意事项**：当前CLS和Monitor MCP服务使用Mock数据（模拟动态生成的日志和监控指标），真实对接腾讯云CLS和Prometheus需要在对应MCP Server中实现真实API调用并配置认证凭据。

---

## 6. 文案规范

### 6.1 产品整体文案风格定义

**风格基调**：**专业简洁**（To B运维工具风格）
- 语气：专业、可靠、直接，不啰嗦、不过度客套
- 避免：过度可爱的emoji堆砌、网络流行语、模糊表述（如"可能有点问题"）
- 技术术语：直接使用行业标准术语（CPU使用率、MTTR、根因分析、告警级别P0/P1），不做过度通俗化
- 状态反馈：明确具体，如"CPU使用率持续超过80%阈值"而非"CPU有点高"
- 诊断过程中的emoji（⏳✅📋🎯🔍🛠️📊）：用于结构化报告和进度展示，提升可读性，属于专业工具类产品的合理使用

### 6.3 面向终端用户的产品文案

| 场景                  | 文案内容                                                     | 风格备注                    |
| --------------------- | ------------------------------------------------------------ | --------------------------- |
| 页面标题（浏览器tab） | "智能OnCall助手"                                             | 简洁                        |
| 侧边栏标题            | "智能OnCall助手"                                             | 品牌一致                    |
| 新建对话按钮          | "+ 新建对话"                                                 | 动词开头，直观              |
| 欢迎语                | "你好！我是智能Oncall小助手"                                 | 友好但不啰嗦                |
| 输入框placeholder     | "问问智能OnCall助手"                                         | 引导性                      |
| 模式选择-快速         | "快速" + "快速对话"副标题 + "新"红色badge                    | 突出新功能                  |
| 模式选择-流式         | "流式" + "流式对话"副标题                                    | 描述准确                    |
| 工具菜单-上传文件     | "上传文件"（带回形针图标）                                   | 直接                        |
| 快速模式加载中        | "正在思考..." + 旋转图标                                     | 简洁，减轻等待焦虑          |
| AI Ops加载遮罩标题    | "智能运维分析中，请稍候..."                                  | 说明在做什么                |
| AI Ops加载遮罩副标题  | "后端正在处理，请耐心等待"                                   | 安抚性文案                  |
| 上传成功消息          | "{filename} 上传到知识库成功"                                | 具体文件名确认，可信度高    |
| 空输入警告            | "请输入消息内容"                                             | 直接提示                    |
| 流式中切换模式        | "请等待当前对话完成后再切换模式"                             | 操作引导，黄色toast         |
| 流式中新建对话        | "请等待当前对话完成后再新建对话"                             | 操作引导                    |
| 网络/HTTP错误         | "抱歉，发送消息时出现错误：{message}"                        | 说明原因，道歉语适度        |
| 文件格式错误          | "只支持上传 TXT 或 Markdown (.md) 格式的文件"                | 明确格式要求                |
| 文件过大（前端）      | "文件大小不能超过50MB"                                       | 具体限制数字                |
| 文件过大（后端）      | "文件大小超过限制（最大 10485760 字节）"                     | 后端精确数字                |
| 删除成功              | "会话已清空"                                                 | 简洁确认，绿色toast         |
| 删除失败              | "删除失败: {message}"                                        | 具体原因                    |
| 模式切换成功          | "已切换到快速模式" / "已切换到流式模式"                      | 操作确认，蓝色info toast    |
| SSE状态事件           | "⏳ {message}"                                                | emoji+状态文字              |
| SSE计划事件           | "📋 执行计划\n{message}\n\n"                                  | 结构化标题                  |
| SSE步骤完成           | "✅ {message}"                                                | 进度感（x/y）               |
| SSE报告事件           | "🎯 诊断报告\n\n{report}"                                     | 结果导向                    |
| 后端日志启动横幅      | "🚀 SuperBizAgent v1.0.0 启动中..." / "🔌 正在连接Milvus..." / "✅ Milvus连接成功" | 开发者友好，emoji提升可读性 |

---

## 7. 非功能性需求

### 7.1 性能要求
- 页面首屏加载时间：< 2秒（本地静态资源，无CDN依赖，仅marked+highlight.js从CDN加载）
- 快速对话接口首token响应：2-5秒（取决于LLM响应速度和RAG检索耗时）
- 流式对话首token延迟：< 3秒
- 文件上传+向量化索引：10MB Markdown文件，索引耗时 < 30秒（取决于embedding API速度）
- AIOps诊断完整流程：1-3分钟（取决于诊断步骤数，通常4-6步，每步含LLM推理+工具调用）
- 健康检查接口：GET /api/health < 50ms响应

### 7.2 权限控制
- **MVP版本无用户认证机制**，面向内网团队部署，默认信任所有访问者
- CORS配置：`allow_origins=["*"]`，允许所有来源访问（生产环境应限制为具体域名）
- 无角色权限区分，所有用户功能一致（均能对话、上传文件、触发诊断）
- MCP服务绑定127.0.0.1，不对外暴露（仅本机主服务可调用）

### 7.3 兼容性

**浏览器支持**：
- Chrome/Edge 90+（推荐，完整支持ES6+、Fetch API、ReadableStream、EventSource、SSE）
- Firefox 88+、Safari 14+（现代浏览器均支持）
- 不支持IE

**操作系统**：
- Windows 10/11（提供start-windows.bat/stop-windows.bat一键脚本）
- macOS（Intel/Apple Silicon，支持Makefile命令）
- Linux（支持Makefile命令+Docker Compose）

**屏幕分辨率**：
- 推荐1280×720及以上（侧边栏260px + 主内容区自适应）
- 最小支持宽度：约768px（低于此宽度侧边栏可能挤压主内容区，无响应式移动端适配）

**后端运行环境**：

- Python版本：3.11 ~ 3.13
- Docker：需安装Docker Desktop（Windows/macOS）或Docker Engine（Linux）用于运行Milvus
- uv包管理器（推荐）或pip

### 7.4 数据安全
- **API Key安全**：DASHSCOPE_API_KEY通过`.env`文件配置，不硬编码在代码中；.env在.gitignore中排除，不进入版本控制
- **文件存储**：上传文档存储在本地`./uploads/`目录，向量数据存储在本地Docker卷`./volumes/`，均不经过第三方云存储
- **MCP通信**：MCP服务绑定127.0.0.1，与主服务之间走本地HTTP，不经过公网
- **日志管理**：使用Loguru按天轮转存储在`./logs/`目录，文件名格式`app_YYYY-MM-DD.log`，避免单文件过大
- **CORS风险**：当前`allow_origins=["*"]`存在跨域风险，生产环境部署必须配置具体允许的域名
- **输入过滤**：用户输入直接传给LLM，无额外内容过滤（内网工具场景可接受）

### 7.5 数据存储

| 数据类型         | 存储位置                      | 保留策略                                     | 容量限制                        | 持久化         |
| ---------------- | ----------------------------- | -------------------------------------------- | ------------------------------- | -------------- |
| 上传文档源文件   | ./uploads/                    | 持久保留，同名文件覆盖                       | 磁盘空间限制                    | ✅ 本地文件系统 |
| 向量索引数据     | Milvus（Docker卷 ./volumes/） | 持久保留，随文件更新重建                     | Milvus集合配置                  | ✅ Docker卷     |
| 会话历史（后端） | 服务内存（MemorySaver）       | 服务重启丢失；单会话保留最近3轮（约7条消息） | 内存限制                        | ❌ 易失         |
| 会话历史（前端） | 浏览器localStorage            | 手动删除或超过50条自动截断最旧               | 约5MB（浏览器localStorage限制） | ✅ 浏览器本地   |
| 应用运行日志     | ./logs/                       | 按天轮转文件                                 | 磁盘空间限制                    | ✅ 本地文件系统 |
| MCP Mock数据     | 内存动态生成                  | 服务重启丢失                                 | 无                              | ❌ 不存储       |

### 7.6 可用性与可靠性
- **Milvus启动检查**：应用启动时lifespan中主动连接Milvus，连接失败阻止服务启动，避免运行时才发现向量库不可用
- **MCP容错降级**：MCP服务不可用时不阻止主服务启动，Agent降级为仅本地工具可用，warning日志提示
- **工具调用重试**：MCP工具调用内置3次指数退避重试，单次工具故障不导致整个诊断流程崩溃
- **全局异常捕获**：API接口均有try/except，异常返回结构化错误响应而非500栈追踪泄露（chat_stream额外format_exception_chain展开ExceptionGroup）
