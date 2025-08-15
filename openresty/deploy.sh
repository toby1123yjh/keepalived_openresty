#!/bin/bash

# OpenResty 部署脚本
# 用于快速部署OpenResty代理服务器

# 设置颜色输出
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 脚本目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 显示帮助信息
show_help() {
    echo "OpenResty 部署脚本"
    echo ""
    echo "用法: $0 [选项]"
    echo ""
    echo "选项:"
    echo "  start     启动OpenResty服务"
    echo "  stop      停止OpenResty服务"
    echo "  restart   重启OpenResty服务"
    echo "  status    查看服务状态"
    echo "  logs      查看服务日志"
    echo "  health    执行健康检查"
    echo "  help      显示此帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 start    # 启动服务"
    echo "  $0 status   # 查看状态"
    echo "  $0 health   # 健康检查"
}

# 检查Docker和Docker Compose
check_requirements() {
    if ! command -v docker >/dev/null 2>&1; then
        echo -e "${RED}错误: 未找到Docker，请先安装Docker${NC}"
        exit 1
    fi
    
    if ! docker compose version >/dev/null 2>&1; then
        echo -e "${RED}错误: 未找到 Docker Compose v2（docker compose），请先安装${NC}"
        exit 1
    fi
}

# 创建必要的目录
create_directories() {
    echo -e "${BLUE}创建必要的目录...${NC}"
    mkdir -p "${SCRIPT_DIR}/logs"
    chmod +x "${SCRIPT_DIR}/scripts"/*.sh 2>/dev/null || true
}

# 启动服务
start_service() {
    echo -e "${BLUE}启动OpenResty服务...${NC}"
    
    check_requirements
    create_directories
    
    cd "${SCRIPT_DIR}"
    
    # 使用 docker compose v2
    docker compose up -d
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ OpenResty服务启动成功${NC}"
        echo ""
        echo "服务信息:"
        echo "  - HTTP管理接口: http://localhost/proxy_status"
        echo "  - 健康检查接口: http://localhost/health"
        echo "  - 代理端口: 2888, 8098"
        echo ""
        echo "使用 '$0 status' 查看服务状态"
        echo "使用 '$0 health' 执行健康检查"
    else
        echo -e "${RED}✗ OpenResty服务启动失败${NC}"
        exit 1
    fi
}

# 停止服务
stop_service() {
    echo -e "${BLUE}停止OpenResty服务...${NC}"
    
    cd "${SCRIPT_DIR}"
    
    docker compose down
    
    echo -e "${GREEN}✓ OpenResty服务已停止${NC}"
}

# 重启服务
restart_service() {
    echo -e "${BLUE}重启OpenResty服务...${NC}"
    stop_service
    sleep 2
    start_service
}

# 查看服务状态
show_status() {
    echo -e "${BLUE}OpenResty服务状态:${NC}"
    echo ""
    
    cd "${SCRIPT_DIR}"
    
    docker compose ps
    
    echo ""
    echo -e "${BLUE}容器详细信息:${NC}"
    docker ps --filter "name=openresty-proxy" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
}

# 查看日志
show_logs() {
    echo -e "${BLUE}OpenResty服务日志:${NC}"
    echo ""
    
    cd "${SCRIPT_DIR}"
    
    docker compose logs -f --tail=50
}

# 执行健康检查
run_health_check() {
    echo -e "${BLUE}执行OpenResty健康检查...${NC}"
    echo ""
    
    if [ -f "${SCRIPT_DIR}/scripts/health_check.sh" ]; then
        bash "${SCRIPT_DIR}/scripts/health_check.sh"
    else
        echo -e "${YELLOW}健康检查脚本不存在，执行简单检查...${NC}"
        
        # 简单的容器状态检查
        if docker ps --filter "name=openresty-proxy" --filter "status=running" | grep -q openresty-proxy; then
            echo -e "${GREEN}✓ OpenResty容器运行正常${NC}"
            
            # 检查HTTP接口
            if curl -s --connect-timeout 3 "http://localhost/health" >/dev/null 2>&1; then
                echo -e "${GREEN}✓ HTTP接口响应正常${NC}"
            else
                echo -e "${RED}✗ HTTP接口无响应${NC}"
            fi
        else
            echo -e "${RED}✗ OpenResty容器未运行${NC}"
        fi
    fi
}

# 主函数
main() {
    case "${1:-help}" in
        start)
            start_service
            ;;
        stop)
            stop_service
            ;;
        restart)
            restart_service
            ;;
        status)
            show_status
            ;;
        logs)
            show_logs
            ;;
        health)
            run_health_check
            ;;
        help|--help|-h)
            show_help
            ;;
        *)
            echo -e "${RED}错误: 未知选项 '$1'${NC}"
            echo ""
            show_help
            exit 1
            ;;
    esac
}

# 执行主函数
main "$@"
