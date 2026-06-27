<#
.SYNOPSIS
    一键部署 Prometheus + Node Exporter 到虚拟机 192.168.88.130
.DESCRIPTION
    通过 SSH/SCP 将配置文件传输到虚拟机，并用 Docker Compose 启动服务。
    需要 SSH 密码认证，脚本会提示输入密码（共 3 次：scp 文件一次，scp 脚本一次，ssh 执行一次）。
#>

$VM_HOST = "192.168.88.130"
$VM_USER = "root"
$PROJECT_DIR = $PSScriptRoot
$PROM_DIR = Join-Path $PROJECT_DIR "prometheus"

Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  Prometheus 一键部署脚本" -ForegroundColor Cyan
Write-Host "  目标: ${VM_USER}@${VM_HOST}" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# 检查 prometheus 目录是否存在
if (-not (Test-Path $PROM_DIR)) {
    Write-Host "[错误] prometheus 目录不存在: $PROM_DIR" -ForegroundColor Red
    exit 1
}

# 步骤 1: 打包文件
Write-Host "[1/5] 打包配置文件..." -ForegroundColor Yellow
$tarFile = Join-Path $PROJECT_DIR "prometheus-deploy.tar.gz"
if (Test-Path $tarFile) { Remove-Item $tarFile -Force }

tar -czf $tarFile -C $PROJECT_DIR "prometheus"
if ($LASTEXITCODE -ne 0) {
    Write-Host "[错误] 打包失败" -ForegroundColor Red
    exit 1
}
Write-Host "[成功] 打包完成: $tarFile" -ForegroundColor Green
Write-Host ""

# 步骤 2: 上传打包文件到虚拟机
Write-Host "[2/5] 上传打包文件到虚拟机 (输入 SSH 密码)..." -ForegroundColor Yellow
scp $tarFile "${VM_USER}@${VM_HOST}:/tmp/prometheus-deploy.tar.gz"
if ($LASTEXITCODE -ne 0) {
    Write-Host "[错误] 上传失败" -ForegroundColor Red
    Remove-Item $tarFile -Force
    exit 1
}
Write-Host "[成功] 文件上传完成" -ForegroundColor Green
Write-Host ""

# 步骤 3: 创建远程部署脚本并上传
Write-Host "[3/5] 上传部署脚本到虚拟机 (输入 SSH 密码)..." -ForegroundColor Yellow

$remoteScript = @'
#!/bin/bash
set -e
echo '--- 创建目录 ---'
mkdir -p /opt/prometheus/rules

echo '--- 解压文件 ---'
tar -xzf /tmp/prometheus-deploy.tar.gz -C /tmp/
cp /tmp/prometheus/prometheus.yml /opt/prometheus/prometheus.yml
cp /tmp/prometheus/rules/alerts.yml /opt/prometheus/rules/alerts.yml
cp /tmp/prometheus/docker-compose.yml /opt/prometheus/docker-compose.yml

echo '--- 检查 Docker ---'
docker --version
docker compose version

echo '--- 停止旧容器（如有）---'
cd /opt/prometheus
docker compose down 2>/dev/null || true

echo '--- 拉取镜像并启动 ---'
docker compose up -d

echo '--- 等待服务启动 ---'
sleep 5

echo '--- 验证服务状态 ---'
docker ps --filter "name=prometheus" --filter "name=node_exporter"

echo '--- 验证 Prometheus 健康 ---'
curl -s http://localhost:9090/-/healthy

echo '--- 验证告警规则 ---'
curl -s http://localhost:9090/api/v1/rules

echo '--- 清理临时文件 ---'
rm -f /tmp/prometheus-deploy.tar.gz
rm -rf /tmp/prometheus

echo ""
echo "========================================"
echo "  Prometheus 部署完成！"
echo "  Web UI: http://192.168.88.130:9090"
echo "========================================"
'@

$localScriptPath = Join-Path $PROJECT_DIR "remote-deploy.sh"
[System.IO.File]::WriteAllText($localScriptPath, $remoteScript, [System.Text.Encoding]::UTF8)

scp $localScriptPath "${VM_USER}@${VM_HOST}:/tmp/remote-deploy.sh"
if ($LASTEXITCODE -ne 0) {
    Write-Host "[错误] 脚本上传失败" -ForegroundColor Red
    Remove-Item $tarFile -Force
    Remove-Item $localScriptPath -Force
    exit 1
}
Write-Host "[成功] 部署脚本上传完成" -ForegroundColor Green
Write-Host ""

# 步骤 4: SSH 执行远程部署脚本
Write-Host "[4/5] 在虚拟机上执行部署 (输入 SSH 密码)..." -ForegroundColor Yellow
ssh "${VM_USER}@${VM_HOST}" "chmod +x /tmp/remote-deploy.sh && bash /tmp/remote-deploy.sh"
$deployResult = $LASTEXITCODE

# 清理本地临时文件
Remove-Item $tarFile -Force
Remove-Item $localScriptPath -Force

if ($deployResult -ne 0) {
    Write-Host "[错误] 远程部署失败" -ForegroundColor Red
    exit 1
}
Write-Host ""

# 步骤 5: 验证
Write-Host "[5/5] 验证 Prometheus 服务..." -ForegroundColor Yellow
try {
    $response = Invoke-WebRequest -Uri "http://${VM_HOST}:9090/-/healthy" -UseBasicParsing -TimeoutSec 10
    if ($response.StatusCode -eq 200) {
        Write-Host "[成功] Prometheus 服务运行正常" -ForegroundColor Green
    }
} catch {
    Write-Host "[警告] 无法从本地访问 Prometheus，请检查防火墙设置" -ForegroundColor Yellow
}
Write-Host ""

Write-Host "========================================" -ForegroundColor Green
Write-Host "  部署完成！" -ForegroundColor Green
Write-Host "  Prometheus: http://${VM_HOST}:9090" -ForegroundColor Green
Write-Host "  告警页面:   http://${VM_HOST}:9090/alerts" -ForegroundColor Green
Write-Host "  规则页面:   http://${VM_HOST}:9090/rules" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
