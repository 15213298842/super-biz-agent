# 云端部署指南

SuperBizAgent 支持多种云端部署方式，本文档涵盖主流云平台的部署方案。

---

## 📋 部署前准备

### 必填项
- ✅ **阿里云 DashScope API Key**：[获取地址](https://dashscope.aliyun.com/)
- ✅ **域名**（可选，推荐配置 HTTPS）

### 功能矩阵

| 部署方案 | 智能对话 | RAG 知识库 | AIOps 诊断 | 部署难度 | 成本 |
|---------|---------|-----------|-----------|---------|------|
| Render（PaaS） | ✅ | ❌（需额外配置） | ❌ | ⭐ 简单 | 免费/低 |
| Docker Compose（单服务器） | ✅ | ✅ | ✅ | ⭐⭐ 中等 | 中 |
| 阿里云 ECS + Docker | ✅ | ✅ | ✅ | ⭐⭐ 中等 | 中 |
| 阿里云函数计算 | ✅ | ❌ | ❌ | ⭐⭐⭐ 复杂 | 低 |
| 腾讯云 CloudBase | ✅ | ❌ | ❌ | ⭐⭐ 中等 | 低 |

> **注意**：RAG 功能需要 Milvus 向量数据库，AIOps 功能需要 MCP 服务接入真实的日志/监控系统。

---

## 🚀 方案一：Render 一键部署（最简单）

Render 是一个 PaaS 平台，类似 Heroku，支持从 Git 仓库一键部署。

### 步骤

1. **Fork 项目到你的 GitHub**

2. **登录 [Render.com](https://render.com)**

3. **创建 Web Service**
   - 点击 "New" → "Web Service"
   - 选择你 Fork 的 GitHub 仓库
   - 配置如下：
     - **Runtime**: Python 3
     - **Build Command**: `pip install -e .`
     - **Start Command**: `uvicorn app.main:app --host 0.0.0.0 --port $PORT`
     - **Region**: 选离你最近的区域

4. **配置环境变量**（Advanced → Environment Variables）

   | 变量名 | 值 | 必填 |
   |--------|-----|------|
   | `DASHSCOPE_API_KEY` | 你的阿里云 DashScope API Key | ✅ |
   | `DASHSCOPE_API_BASE` | `https://dashscope.aliyuncs.com/compatible-mode/v1` | ✅ |
   | `DASHSCOPE_MODEL` | `qwen-max` | - |
   | `PYTHON_VERSION` | `3.11.0` | - |
   | `MILVUS_HOST` | （留空，RAG 功能不可用） | - |

5. **点击 Deploy，等待部署完成**

6. **访问服务**：部署成功后，Render 会分配一个 `xxx.onrender.com` 的域名

### 优缺点
- ✅ 优点：最简单，无需运维，自动 HTTPS
- ❌ 缺点：免费版有休眠限制，RAG/AIOps 功能不可用

---

## 🚀 方案二：Docker Compose 部署（推荐，功能最全）

适用于任何云服务器（阿里云 ECS、腾讯云 CVM、AWS EC2 等）。

### 前置要求
- 一台 Linux 云服务器（推荐 2C4G 以上）
- 已安装 Docker 和 Docker Compose
- 已开放端口：80, 443, 9900

### 部署步骤

#### 1. 登录服务器并拉取代码

```bash
git clone <你的仓库地址>
cd super_biz_agent_py
```

#### 2. 配置环境变量

```bash
cp .env.example .env
vim .env
```

至少配置：
```env
DASHSCOPE_API_KEY=你的API密钥
DASHSCOPE_API_BASE=https://dashscope.aliyuncs.com/compatible-mode/v1
DASHSCOPE_MODEL=qwen-max
```

#### 3. 一键启动所有服务

```bash
docker compose -f docker-compose.cloud.yml up -d
```

#### 4. 查看服务状态

```bash
# 查看所有容器状态
docker compose -f docker-compose.cloud.yml ps

# 查看主服务日志
docker logs superbiz-web -f

# 查看 Milvus 日志
docker logs superbiz-milvus -f
```

#### 5. 上传文档到向量库

```bash
# 等待服务启动后，上传 aiops-docs 目录下的文档
for f in aiops-docs/*.md; do
  curl -X POST http://localhost:9900/api/upload -F "file=@$f"
done
```

#### 6. 访问服务

| 服务 | 地址 |
|------|------|
| Web 界面 | http://服务器IP:9900 |
| API 文档 | http://服务器IP:9900/docs |
| Milvus Web UI | http://服务器IP:8000 |
| MinIO 控制台 | http://服务器IP:9001 (admin/minioadmin) |

### 配置 Nginx 反向代理（推荐）

使用 Nginx 配置域名和 HTTPS：

```nginx
server {
    listen 80;
    server_name your-domain.com;

    location / {
        proxy_pass http://127.0.0.1:9900;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
        
        # SSE 流式输出支持
        proxy_buffering off;
        proxy_cache off;
        chunked_transfer_encoding off;
    }
}
```

然后使用 Let's Encrypt 配置 HTTPS：
```bash
certbot --nginx -d your-domain.com
```

### 常用运维命令

```bash
# 启动服务
docker compose -f docker-compose.cloud.yml up -d

# 停止服务
docker compose -f docker-compose.cloud.yml down

# 重启服务
docker compose -f docker-compose.cloud.yml restart

# 更新代码后重新构建
docker compose -f docker-compose.cloud.yml up -d --build web

# 查看日志
docker compose -f docker-compose.cloud.yml logs -f web
```

---

## 🚀 方案三：阿里云 ECS 部署

### 1. 购买 ECS 实例
- 推荐配置：2核4G以上，系统盘 40G+
- 操作系统：Ubuntu 22.04 LTS 或 CentOS 7+
- 安全组开放端口：80, 443, 22, 9900

### 2. 安装 Docker

```bash
# Ubuntu/Debian
curl -fsSL https://get.docker.com | bash -s docker --mirror Aliyun
systemctl enable docker
systemctl start docker

# 验证
docker --version
docker compose version
```

### 3. 部署项目

参考「方案二：Docker Compose 部署」

### 4. 配置阿里云域名解析
- 在阿里云控制台添加 A 记录指向 ECS 公网 IP
- 配置 Nginx + HTTPS（可使用阿里云免费证书）

---

## 🚀 方案四：使用 Zilliz Cloud（托管 Milvus）

如果不想自己维护 Milvus，可以使用 Zilliz Cloud（Milvus 官方托管服务）。

### 步骤

1. **注册 [Zilliz Cloud](https://cloud.zilliz.com/)**

2. **创建 Serverless 集群**，获取连接信息：
   - Public Endpoint
   - API Key

3. **配置环境变量**

```env
MILVUS_HOST=你的zilliz端点（如 in01-xxx.ali-cn-hangzhou.vectordb.zilliz.com.cn）
MILVUS_PORT=19530
# 如果需要认证
MILVUS_USER=db_admin
MILVUS_PASSWORD=你的密码
```

> **注意**：当前代码可能需要调整以支持认证的 Milvus 连接。

---

## 🔒 安全建议

### 1. 配置访问认证
部署到公网后，建议添加身份认证：
- 使用 Nginx Basic Auth
- 或在应用层添加登录功能

### 2. 限制 API 访问
- 配置防火墙规则，只允许必要端口
- 使用 CORS 限制访问来源

### 3. HTTPS
- 生产环境务必使用 HTTPS
- 可使用 Let's Encrypt 免费证书

### 4. API Key 安全
- 不要把 `.env` 文件提交到 Git
- 使用云平台的 Secret 管理功能

---

## 📊 监控与日志

### 查看应用日志
```bash
# Docker 方式
docker logs superbiz-web -f

# 日志文件
tail -f logs/app_$(date +%Y-%m-%d).log
```

### 健康检查
```bash
curl http://localhost:9900/health
```

---

## ❓ 常见问题

### Q: 部署后无法访问？
A: 检查安全组/防火墙是否开放了对应端口，确认服务是否正常启动。

### Q: Milvus 启动失败？
A: 确保服务器内存至少 2G，检查 Docker 资源限制。

### Q: API 调用报错？
A: 检查 `DASHSCOPE_API_KEY` 是否正确，查看应用日志获取详细错误信息。

### Q: 如何更新代码？
A: 
```bash
git pull
docker compose -f docker-compose.cloud.yml up -d --build web
```

---

## 📞 技术支持

如遇部署问题，请查看：
- 项目 README.md
- 日志文件：`logs/` 目录
- Docker 容器日志
