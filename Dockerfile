# SuperBizAgent Dockerfile
# 多阶段构建，减小镜像体积

# ===== 构建阶段 =====
FROM python:3.11-slim AS builder

WORKDIR /app

# 安装构建依赖
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    gcc \
    && rm -rf /var/lib/apt/lists/*

# 复制项目依赖描述文件
COPY pyproject.toml ./
COPY uv.lock ./
COPY README.md ./

# 复制源码（非可编辑安装也需要源码）
COPY app/ ./app/
COPY mcp_servers/ ./mcp_servers/

# 安装 uv 并创建虚拟环境
RUN pip install --no-cache-dir uv && \
    uv venv /opt/venv && \
    . /opt/venv/bin/activate && \
    uv pip install --no-cache .

# ===== 运行阶段 =====
FROM python:3.11-slim AS runner

WORKDIR /app

# 安装运行时依赖（curl 用于健康检查）
RUN apt-get update && apt-get install -y --no-install-recommends \
    curl \
    && rm -rf /var/lib/apt/lists/*

# 从构建阶段复制虚拟环境
COPY --from=builder /opt/venv /opt/venv

# 设置环境变量
ENV PATH="/opt/venv/bin:$PATH" \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    PORT=9900

# 复制应用代码
COPY app/ ./app/
COPY static/ ./static/
COPY aiops-docs/ ./aiops-docs/
COPY mcp_servers/ ./mcp_servers/

# 创建必要目录
RUN mkdir -p logs uploads

# 暴露端口
EXPOSE 9900

# 健康检查（给 Milvus 足够的启动时间）
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=5 \
    CMD curl -sf http://localhost:9900/health || exit 1

# 启动命令
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "9900", "--workers", "1"]
