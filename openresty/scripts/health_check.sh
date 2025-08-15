#!/bin/bash

# OpenResty 健康检查脚本
# 用于检查OpenResty服务是否正常运行

# 设置颜色输出
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
NC='\033[0m' # No Color

# 检查OpenResty进程
check_process() {
    if pidof openresty >/dev/null 2>&1 || pidof nginx >/dev/null 2>&1; then
        echo -e "${GREEN}✓ OpenResty进程运行正常${NC}"
        return 0
    else
        echo -e "${RED}✗ OpenResty进程未运行${NC}"
        return 1
    fi
}

# 检查监听端口
check_ports() {
    local ports=("80" "2888" "8098")
    local all_ok=true
    
    for port in "${ports[@]}"; do
        if netstat -tln 2>/dev/null | grep -q ":${port} " || ss -tln 2>/dev/null | grep -q ":${port} "; then
            echo -e "${GREEN}✓ 端口 ${port} 监听正常${NC}"
        else
            echo -e "${RED}✗ 端口 ${port} 未监听${NC}"
            all_ok=false
        fi
    done
    
    if [ "$all_ok" = true ]; then
        return 0
    else
        return 1
    fi
}

# 检查HTTP接口
check_http_api() {
    local endpoints=("/health" "/proxy_status")
    local all_ok=true
    
    for endpoint in "${endpoints[@]}"; do
        if curl -s --connect-timeout 3 --max-time 5 "http://localhost${endpoint}" >/dev/null 2>&1; then
            echo -e "${GREEN}✓ HTTP接口 ${endpoint} 响应正常${NC}"
        else
            echo -e "${RED}✗ HTTP接口 ${endpoint} 无响应${NC}"
            all_ok=false
        fi
    done
    
    if [ "$all_ok" = true ]; then
        return 0
    else
        return 1
    fi
}

# 检查外网连通性（可选）
check_external_connectivity() {
    if curl -s --connect-timeout 5 --max-time 10 --head "https://www.baidu.com" >/dev/null 2>&1; then
        echo -e "${GREEN}✓ 外网连通性正常${NC}"
        return 0
    else
        echo -e "${YELLOW}⚠ 外网连通性检查失败（可能是网络问题）${NC}"
        return 1
    fi
}

# 主函数
main() {
    echo "OpenResty 健康检查开始..."
    echo "================================"
    
    local exit_code=0
    
    # 执行各项检查
    check_process || exit_code=1
    check_ports || exit_code=1
    check_http_api || exit_code=1
    
    # 可选检查（不影响整体结果）
    check_external_connectivity
    
    echo "================================"
    
    if [ $exit_code -eq 0 ]; then
        echo -e "${GREEN}✓ OpenResty 健康检查通过${NC}"
    else
        echo -e "${RED}✗ OpenResty 健康检查失败${NC}"
    fi
    
    exit $exit_code
}

# 如果脚本被直接执行
if [ "${BASH_SOURCE[0]}" == "${0}" ]; then
    main "$@"
fi
