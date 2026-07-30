#!/bin/bash
# SuperBizAgent 一键云端部署脚本
# 适用于 Linux 服务器（阿里云 ECS、腾讯云 CVM、AWS EC2 等）
# 用法：
#   chmod +x deploy.sh
#   ./deploy.sh          # 完整部署（含 Milvus + MCP）
#   ./deploy.sh lite     # 轻量部署（仅智能对话）

set -e

# ===== 颜色定义 =====
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
CYAN='\033[0;36m'
NC='\033[0m'

# ===== 配置 =====
COMPOSE_FILE="docker-compose.cloud.yml"
LITE_FILE="docker-compose.lite.yml"
ENV_FILE=".env"
ENV_TEMPLATE=".env.production"

echo -e "${GREEN}═══════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}  SuperBizAgent 云端部署脚本${NC}"
echo -e "${GREEN}═══════════════════════════════════════════════════════${NC}"
echo ""

# ===== 检查部署模式 =====
MODE="${1:-full}"
if [ "$MODE" = "lite" ]; then
    COMPOSE_FILE="$LITE_FILE"
    echo -e "${YELLOW}部署模式：轻量版（仅智能对话，无 RAG/AIOps）${NC}"
else
    echo -e "${YELLOW}部署模式：完整版（含 Milvus + MCP + RAG + AIOps）${NC}"
fi
echo ""

# ===== 步骤 1: 检查 Docker =====
echo -e "${CYAN}[1/6] 检查 Docker 环境...${NC}"
if ! command -v docker &> /dev/null; then
    echo -e "${YELLOW}Docker 未安装，正在安装...${NC}"
    curl -fsSL https://get.docker.com | bash -s docker --mirror Aliyun
    systemctl enable docker
    systemctl start docker
    echo -e "${GREEN}Docker 安装完成${NC}"
else
    echo -e "${GREEN}Docker 已安装: $(docker --version)${NC}"
fi

if ! docker compose version &> /dev/null; then
    echo -e "${RED}Docker Compose 不可用，请升级 Docker${NC}"
    exit 1
fi
echo ""

# ===== 步骤 2: 检查 .env 配置 =====
echo -e "${CYAN}[2/6] 检查环境配置...${NC}"
if [ ! -f "$ENV_FILE" ]; then
    if [ -f "$ENV_TEMPLATE" ]; then
        cp "$ENV_TEMPLATE" "$ENV_FILE"
        echo -e "${YELLOW}已从模板创建 .env 文件${NC}"
    else
        echo -e "${RED}.env 文件不存在，且未找到模板${NC}"
        exit 1
    fi
fi

# 检查 API Key 是否已配置
API_KEY=$(grep -E "^DASHSCOPE_API_KEY=" "$ENV_FILE" | cut -d'=' -f2)
if [ -z "$API_KEY" ] || [ "$API_KEY" = "在此填入你的API密钥" ]; then
    echo -e "${RED}请先编辑 .env 文件，填入 DASHSCOPE_API_KEY${NC}"
    echo -e "${YELLOW}  vim .env${NC}"
    exit 1
fi
echo -e "${GREEN}API Key 已配置${NC}"
echo ""

# ===== 步骤 3: 构建镜像 =====
echo -e "${CYAN}[3/6] 构建 Docker 镜像...${NC}"
echo -e "${YELLOW}（首次构建需要 3-5 分钟，请耐心等待）${NC}"
docker compose -f "$COMPOSE_FILE" build
echo -e "${GREEN}镜像构建完成${NC}"
echo ""

# ===== 步骤 4: 启动服务 =====
echo -e "${CYAN}[4/6] 启动所有服务...${NC}"
docker compose -f "$COMPOSE_FILE" up -d
echo -e "${GREEN}服务启动命令已执行${NC}"
echo ""

# ===== 步骤 5: 等待服务就绪 =====
echo -e "${CYAN}[5/6] 等待服务就绪...${NC}"
MAX_WAIT=120
WAITED=0
while [ $WAITED -lt $MAX_WAIT ]; do
    if curl -sf http://localhost:9900/health &> /dev/null || curl -sf http://localhost:9900/docs &> /dev/null; then
        echo ""
        echo -e "${GREEN}服务已就绪！${NC}"
        break
    fi
    printf "."
    sleep 3
    WAITED=$((WAITED + 3))
done

if [ $WAITED -ge $MAX_WAIT ]; then
    echo ""
    echo -e "${YELLOW}服务启动较慢，请稍后手动检查${NC}"
    echo -e "${YELLOW}查看日志: docker compose -f $COMPOSE_FILE logs -f${NC}"
fi
echo ""

# ===== 步骤 6: 上传文档到向量库（仅完整版）=====
if [ "$MODE" != "lite" ]; then
    echo -e "${CYAN}[6/6] 上传知识库文档...${NC}"
    sleep 5
    UPLOADED=0
    FAILED=0
    for f in aiops-docs/*.md; do
        if [ -f "$f" ]; then
            echo -ne "  上传: $(basename $f) ... "
            if curl -sf -X POST http://localhost:9900/api/upload -F "file=@$f" &> /dev/null; then
                echo -e "${GREEN}成功${NC}"
                UPLOADED=$((UPLOADED + 1))
            else
                echo -e "${RED}失败${NC}"
                FAILED=$((FAILED + 1))
            fi
            sleep 1
        fi
    done
    echo -e "${GREEN}文档上传完成: 成功 $UPLOADED 个, 失败 $FAILED 个${NC}"
else
    echo -e "${CYAN}[6/6] 跳过文档上传（轻量模式）${NC}"
fi
echo ""

# ===== 部署完成 =====
SERVER_IP=$(curl -s ifconfig.me 2>/dev/null || echo "服务器IP")
echo -e "${GREEN}═══════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}  部署完成！${NC}"
echo -e "${GREEN}═══════════════════════════════════════════════════════${NC}"
echo ""
echo -e "${CYAN}访问地址:${NC}"
echo -e "  Web 界面:  http://$SERVER_IP"
echo -e "  API 文档:  http://$SERVER_IP/docs"
if [ "$MODE" != "lite" ]; then
    echo -e "  Milvus UI: http://$SERVER_IP:8000"
    echo -e "  MinIO:     http://$SERVER_IP:9001 (admin/minioadmin)"
fi
echo ""
echo -e "${CYAN}常用命令:${NC}"
echo -e "  查看状态:  docker compose -f $COMPOSE_FILE ps"
echo -e "  查看日志:  docker compose -f $COMPOSE_FILE logs -f web"
echo -e "  停止服务:  docker compose -f $COMPOSE_FILE down"
echo -e "  重启服务:  docker compose -f $COMPOSE_FILE restart"
echo -e "  更新代码:  git pull && docker compose -f $COMPOSE_FILE up -d --build"
echo ""
echo -e "${CYAN}安全提醒:${NC}"
echo -e "  1. 生产环境请配置 HTTPS（参考 nginx/nginx.conf）"
echo -e "  2. 建议修改 MinIO 默认密码"
echo -e "  3. 建议配置防火墙，仅开放必要端口（80, 443）"
echo -e "${GREEN}═══════════════════════════════════════════════════════${NC}"
