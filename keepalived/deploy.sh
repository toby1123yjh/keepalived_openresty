#!/bin/bash

# Keepalived 部署脚本
# 用于快速部署Keepalived高可用服务

# 设置颜色输出
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 脚本目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 默认节点类型
NODE_TYPE=""

# 显示帮助信息
show_help() {
    echo "Keepalived 部署脚本"
    echo ""
    echo "用法: $0 [节点类型] [操作]"
    echo ""
    echo "节点类型:"
    echo "  master    部署主节点"
    echo "  backup    部署备节点"
    echo ""
    echo "操作:"
    echo "  start     启动Keepalived服务"
    echo "  stop      停止Keepalived服务"
    echo "  restart   重启Keepalived服务"
    echo "  status    查看服务状态"
    echo "  logs      查看服务日志"
    echo "  check     检查VIP状态"
    echo "  help      显示此帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 master start    # 启动主节点"
    echo "  $0 backup start    # 启动备节点"
    echo "  $0 master status   # 查看主节点状态"
    echo "  $0 backup check    # 检查备节点VIP状态"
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

# 检查节点类型
check_node_type() {
    if [ -z "$NODE_TYPE" ]; then
        echo -e "${RED}错误: 请指定节点类型 (master 或 backup)${NC}"
        show_help
        exit 1
    fi
    
    if [ "$NODE_TYPE" != "master" ] && [ "$NODE_TYPE" != "backup" ]; then
        echo -e "${RED}错误: 无效的节点类型 '$NODE_TYPE'，必须是 master 或 backup${NC}"
        exit 1
    fi
}

# 创建必要的目录
create_directories() {
    echo -e "${BLUE}创建必要的目录...${NC}"
    mkdir -p "${SCRIPT_DIR}/logs"
    chmod +x "${SCRIPT_DIR}/scripts"/*.sh 2>/dev/null || true
}

# 检查网络接口
check_network_interface() {
    local interface="${KEEPALIVED_INTERFACE:-eth0}"
    
    if ! ip link show "$interface" >/dev/null 2>&1; then
        echo -e "${YELLOW}警告: 网络接口 $interface 不存在${NC}"
        echo -e "${YELLOW}请检查配置文件中的interface设置${NC}"
        
        echo -e "${BLUE}可用的网络接口:${NC}"
        ip link show | grep -E '^[0-9]+:' | awk -F': ' '{print "  " $2}' | sed 's/@.*//'
    fi
}

# 启动服务
start_service() {
    echo -e "${BLUE}启动Keepalived ${NODE_TYPE} 节点...${NC}"
    
    check_requirements
    check_node_type
    create_directories
    check_network_interface
    
    cd "${SCRIPT_DIR}"
    
    local compose_file="docker-compose-${NODE_TYPE}.yml"
    
    if [ ! -f "$compose_file" ]; then
        echo -e "${RED}错误: 配置文件 $compose_file 不存在${NC}"
        exit 1
    fi
    
    # 使用 docker compose v2
    docker compose -f "$compose_file" up -d
    
    if [ $? -eq 0 ]; then
        echo -e "${GREEN}✓ Keepalived ${NODE_TYPE} 节点启动成功${NC}"
        echo ""
        echo "服务信息:"
        echo "  - 节点类型: $NODE_TYPE"
        echo "  - 容器名称: keepalived-$NODE_TYPE"
        echo "  - VIP地址: 10.0.0.10"
        echo ""
        echo "使用 '$0 $NODE_TYPE status' 查看服务状态"
        echo "使用 '$0 $NODE_TYPE check' 检查VIP状态"
    else
        echo -e "${RED}✗ Keepalived ${NODE_TYPE} 节点启动失败${NC}"
        exit 1
    fi
}

# 停止服务
stop_service() {
    echo -e "${BLUE}停止Keepalived ${NODE_TYPE} 节点...${NC}"
    
    check_node_type
    cd "${SCRIPT_DIR}"
    
    local compose_file="docker-compose-${NODE_TYPE}.yml"
    
    docker compose -f "$compose_file" down
    
    echo -e "${GREEN}✓ Keepalived ${NODE_TYPE} 节点已停止${NC}"
}

# 重启服务
restart_service() {
    echo -e "${BLUE}重启Keepalived ${NODE_TYPE} 节点...${NC}"
    stop_service
    sleep 3
    start_service
}

# 查看服务状态
show_status() {
    echo -e "${BLUE}Keepalived ${NODE_TYPE} 节点状态:${NC}"
    echo ""
    
    check_node_type
    cd "${SCRIPT_DIR}"
    
    local compose_file="docker-compose-${NODE_TYPE}.yml"
    
    docker compose -f "$compose_file" ps
    
    echo ""
    echo -e "${BLUE}容器详细信息:${NC}"
    docker ps --filter "name=keepalived-$NODE_TYPE" --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
}

# 查看日志
show_logs() {
    echo -e "${BLUE}Keepalived ${NODE_TYPE} 节点日志:${NC}"
    echo ""
    
    check_node_type
    cd "${SCRIPT_DIR}"
    
    local compose_file="docker-compose-${NODE_TYPE}.yml"
    
    docker compose -f "$compose_file" logs -f --tail=50
}

# 检查VIP状态
check_vip_status() {
    echo -e "${BLUE}检查VIP状态...${NC}"
    echo ""
    
    local vip="10.0.0.10"
    
    # 检查VIP是否绑定到本机
    if ip addr show | grep -q "$vip"; then
        echo -e "${GREEN}✓ VIP $vip 已绑定到本机${NC}"
        echo -e "${GREEN}✓ 当前节点为 MASTER 状态${NC}"
    else
        echo -e "${YELLOW}○ VIP $vip 未绑定到本机${NC}"
        echo -e "${YELLOW}○ 当前节点为 BACKUP 状态${NC}"
    fi
    
    # 检查VIP连通性
    echo ""
    echo -e "${BLUE}检查VIP连通性:${NC}"
    if ping -c 1 -W 2 "$vip" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ VIP $vip 可达${NC}"
    else
        echo -e "${RED}✗ VIP $vip 不可达${NC}"
    fi
    
    # 显示Keepalived进程状态
    echo ""
    echo -e "${BLUE}Keepalived进程状态:${NC}"
    if docker ps --filter "name=keepalived-$NODE_TYPE" --filter "status=running" | grep -q keepalived; then
        echo -e "${GREEN}✓ Keepalived容器运行正常${NC}"
    else
        echo -e "${RED}✗ Keepalived容器未运行${NC}"
    fi
}

# 主函数
main() {
    # 解析参数
    if [ $# -eq 0 ]; then
        show_help
        exit 0
    fi
    
    # 第一个参数是节点类型或帮助
    if [ "$1" = "help" ] || [ "$1" = "--help" ] || [ "$1" = "-h" ]; then
        show_help
        exit 0
    fi
    
    NODE_TYPE="$1"
    ACTION="${2:-help}"
    
    case "$ACTION" in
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
        check)
            check_vip_status
            ;;
        help|--help|-h)
            show_help
            ;;
        *)
            echo -e "${RED}错误: 未知操作 '$ACTION'${NC}"
            echo ""
            show_help
            exit 1
            ;;
    esac
}

# 执行主函数
main "$@"
