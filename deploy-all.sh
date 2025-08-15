#!/bin/bash

# 高可用网络代理架构 - 一键部署脚本
# 用于快速部署整个高可用架构

# 设置颜色输出
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 脚本目录
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 配置变量
VIP="10.0.0.10"
MASTER_NODE="10.0.0.11"
BACKUP_NODE="10.0.0.12"
INTERFACE="eth0"
CURRENT_IP=""

# 显示帮助信息
show_help() {
    echo "高可用网络代理架构 - 一键部署脚本"
    echo ""
    echo "用法: $0 [节点类型] [操作]"
    echo ""
    echo "节点类型:"
    echo "  master      部署主节点 (北京: $MASTER_NODE)"
    echo "  backup      部署备节点 (武汉: $BACKUP_NODE)"
    echo "  all         部署所有组件 (自动检测节点类型)"
    echo ""
    echo "操作:"
    echo "  deploy      部署服务"
    echo "  start       启动所有服务"
    echo "  stop        停止所有服务"
    echo "  restart     重启所有服务"
    echo "  status      查看所有服务状态"
    echo "  health      执行健康检查"
    echo "  help        显示此帮助信息"
    echo ""
    echo "示例:"
    echo "  $0 master deploy    # 部署主节点"
    echo "  $0 backup deploy    # 部署备节点"
    echo "  $0 all status       # 查看所有服务状态"
}

# 获取本机IP地址
get_local_ip() {
    CURRENT_IP=$(ip route get 8.8.8.8 2>/dev/null | grep -oP 'src \K\S+' || echo "unknown")
    echo "检测到本机IP: $CURRENT_IP"
}

# 自动检测节点类型
detect_node_type() {
    get_local_ip
    
    if [ "$CURRENT_IP" = "$MASTER_NODE" ]; then
        echo "master"
    elif [ "$CURRENT_IP" = "$BACKUP_NODE" ]; then
        echo "backup"
    else
        echo "backup"
    fi
}

# 检查环境要求
check_requirements() {
    echo -e "${BLUE}检查环境要求...${NC}"
    
    # 检查Docker
    if ! command -v docker >/dev/null 2>&1; then
        echo -e "${RED}错误: 未找到Docker，请先安装Docker${NC}"
        exit 1
    fi
    
    # 检查Docker Compose v2
    if ! docker compose version >/dev/null 2>&1; then
        echo -e "${RED}错误: 未找到 Docker Compose v2（docker compose），请先安装${NC}"
        exit 1
    fi
    
    # 检查权限
    if [ "$(id -u)" != "0" ] && ! groups | grep -q docker; then
        echo -e "${YELLOW}警告: 当前用户不在docker组中，可能需要sudo权限${NC}"
    fi
    
    echo -e "${GREEN}✓ 环境检查通过${NC}"
}

# 创建必要的目录
create_directories() {
    echo -e "${BLUE}创建必要的目录...${NC}"
    
    mkdir -p "${SCRIPT_DIR}/openresty/logs"
    mkdir -p "${SCRIPT_DIR}/keepalived/logs"
    
    # 设置脚本执行权限
    find "${SCRIPT_DIR}" -name "*.sh" -exec chmod +x {} \;
    
    echo -e "${GREEN}✓ 目录创建完成${NC}"
}

# 部署OpenResty
deploy_openresty() {
    echo -e "${BLUE}部署OpenResty代理服务...${NC}"
    
    cd "${SCRIPT_DIR}/openresty"
    
    if [ -f "deploy.sh" ]; then
        ./deploy.sh start
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}✓ OpenResty部署成功${NC}"
        else
            echo -e "${RED}✗ OpenResty部署失败${NC}"
            return 1
        fi
    else
        echo -e "${RED}错误: 未找到OpenResty部署脚本${NC}"
        return 1
    fi
}

# 部署Keepalived
deploy_keepalived() {
    local node_type="$1"
    
    echo -e "${BLUE}部署Keepalived高可用服务 (${node_type})...${NC}"
    
    cd "${SCRIPT_DIR}/keepalived"
    
    if [ -f "deploy.sh" ]; then
        ./deploy.sh "$node_type" start
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}✓ Keepalived (${node_type}) 部署成功${NC}"
        else
            echo -e "${RED}✗ Keepalived (${node_type}) 部署失败${NC}"
            return 1
        fi
    else
        echo -e "${RED}错误: 未找到Keepalived部署脚本${NC}"
        return 1
    fi
}


# 部署主节点
deploy_master() {
    echo -e "${BLUE}部署主节点 ($MASTER_NODE)...${NC}"
    
    check_requirements
    create_directories
    
    # 无 LVS：跳过 DR 配置
    
    # 部署OpenResty
    deploy_openresty || return 1
    
    # 传递网络接口给 Keepalived 部署脚本
    export KEEPALIVED_INTERFACE="$INTERFACE"
    # 部署Keepalived主节点
    deploy_keepalived "master" || return 1
    
    echo -e "${GREEN}✓ 主节点部署完成${NC}"
}

# 部署备节点
deploy_backup() {
    echo -e "${BLUE}部署备节点 ($BACKUP_NODE)...${NC}"
    
    check_requirements
    create_directories
    
    # 无 LVS：跳过 DR 配置
    
    # 部署OpenResty
    deploy_openresty || return 1
    
    # 传递网络接口给 Keepalived 部署脚本
    export KEEPALIVED_INTERFACE="$INTERFACE"
    # 部署Keepalived备节点
    deploy_keepalived "backup" || return 1
    
    echo -e "${GREEN}✓ 备节点部署完成${NC}"
}


# 启动所有服务
start_all() {
    local node_type="$1"
    
    echo -e "${BLUE}启动所有服务...${NC}"
    
    case "$node_type" in
        "master"|"backup")
            cd "${SCRIPT_DIR}/openresty" && ./deploy.sh start
            export KEEPALIVED_INTERFACE="$INTERFACE"
            cd "${SCRIPT_DIR}/keepalived" && ./deploy.sh "$node_type" start
            ;;
        *)
            echo -e "${RED}错误: 未知节点类型 '$node_type'${NC}"
            return 1
            ;;
    esac
    
    echo -e "${GREEN}✓ 所有服务启动完成${NC}"
}

# 停止所有服务
stop_all() {
    local node_type="$1"
    
    echo -e "${BLUE}停止所有服务...${NC}"
    
    case "$node_type" in
        "master"|"backup")
            cd "${SCRIPT_DIR}/keepalived" && ./deploy.sh "$node_type" stop
            cd "${SCRIPT_DIR}/openresty" && ./deploy.sh stop
            ;;
        *)
            echo -e "${RED}错误: 未知节点类型 '$node_type'${NC}"
            return 1
            ;;
    esac
    
    echo -e "${GREEN}✓ 所有服务停止完成${NC}"
}

# 查看所有服务状态
show_all_status() {
    local node_type="$1"
    
    echo -e "${BLUE}查看所有服务状态...${NC}"
    echo ""
    
    case "$node_type" in
        "master"|"backup")
            echo -e "${BLUE}OpenResty状态:${NC}"
            cd "${SCRIPT_DIR}/openresty" && ./deploy.sh status
            echo ""
            
            echo -e "${BLUE}Keepalived状态:${NC}"
            cd "${SCRIPT_DIR}/keepalived" && ./deploy.sh "$node_type" status
            echo ""
            ;;
        *)
            echo -e "${RED}错误: 未知节点类型 '$node_type'${NC}"
            return 1
            ;;
    esac
}

# 执行健康检查
run_health_check() {
    local node_type="$1"
    
    echo -e "${BLUE}执行健康检查...${NC}"
    echo ""
    
    case "$node_type" in
        "master"|"backup")
            echo -e "${BLUE}OpenResty健康检查:${NC}"
            cd "${SCRIPT_DIR}/openresty" && ./deploy.sh health
            echo ""
            
            echo -e "${BLUE}Keepalived VIP检查:${NC}"
            cd "${SCRIPT_DIR}/keepalived" && ./deploy.sh "$node_type" check
            echo ""
            ;;
        *)
            echo -e "${RED}错误: 未知节点类型 '$node_type'${NC}"
            return 1
            ;;
    esac
    
    # 通用连通性检查
    echo -e "${BLUE}VIP连通性检查:${NC}"
    if ping -c 3 -W 2 "$VIP" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ VIP $VIP 可达${NC}"
    else
        echo -e "${RED}✗ VIP $VIP 不可达${NC}"
    fi
}

# 主函数
main() {
    # 解析参数
    if [ $# -eq 0 ]; then
        show_help
        exit 0
    fi
    
    local node_type="$1"
    local action="${2:-deploy}"
    
    # 处理帮助
    if [ "$node_type" = "help" ] || [ "$node_type" = "--help" ] || [ "$node_type" = "-h" ]; then
        show_help
        exit 0
    fi
    
    # 自动检测节点类型
    if [ "$node_type" = "all" ]; then
        node_type=$(detect_node_type)
        echo -e "${BLUE}自动检测节点类型: $node_type${NC}"
    fi
    
    # 执行操作
    case "$action" in
        deploy)
            case "$node_type" in
                master)
                    deploy_master
                    ;;
                backup)
                    deploy_backup
                    ;;
                *)
                    echo -e "${RED}错误: 未知节点类型 '$node_type'${NC}"
                    show_help
                    exit 1
                    ;;
            esac
            ;;
        start)
            start_all "$node_type"
            ;;
        stop)
            stop_all "$node_type"
            ;;
        restart)
            stop_all "$node_type"
            sleep 3
            start_all "$node_type"
            ;;
        status)
            show_all_status "$node_type"
            ;;
        health)
            run_health_check "$node_type"
            ;;
        help|--help|-h)
            show_help
            ;;
        *)
            echo -e "${RED}错误: 未知操作 '$action'${NC}"
            echo ""
            show_help
            exit 1
            ;;
    esac
}

# 执行主函数
main "$@"
