#!/bin/bash

# Keepalived 服务健康检查脚本
# 用于检查代理服务是否正常运行

# 设置日志文件
LOG_FILE="/var/log/keepalived_check.log"

# 记录日志函数
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" >> "$LOG_FILE"
}

# 检查OpenResty/Nginx进程
check_process() {
    if pidof openresty >/dev/null 2>&1 || pidof nginx >/dev/null 2>&1; then
        return 0
    else
        log_message "ERROR: OpenResty/Nginx进程未运行"
        return 1
    fi
}

# 检查关键端口监听状态
check_ports() {
    local ports=("80" "2888" "8098")
    
    for port in "${ports[@]}"; do
        if ! netstat -tln 2>/dev/null | grep -q ":${port} " && ! ss -tln 2>/dev/null | grep -q ":${port} "; then
            log_message "ERROR: 端口 ${port} 未监听"
            return 1
        fi
    done
    
    return 0
}

# 检查HTTP健康接口
check_http_health() {
    local health_url="http://localhost/health"
    
    if curl -s --connect-timeout 3 --max-time 5 "$health_url" | grep -q "OK"; then
        return 0
    else
        log_message "ERROR: HTTP健康检查接口无响应"
        return 1
    fi
}

# 检查代理功能（可选）
check_proxy_function() {
    # 检查代理状态接口
    local status_url="http://localhost/proxy_status"
    
    if curl -s --connect-timeout 3 --max-time 5 "$status_url" | grep -q "running"; then
        return 0
    else
        log_message "WARNING: 代理状态接口响应异常"
        return 1
    fi
}

# 检查外网连通性（可选，不影响主要判断）
check_external_connectivity() {
    if curl -s --connect-timeout 5 --max-time 10 --head "https://www.baidu.com" >/dev/null 2>&1; then
        return 0
    else
        log_message "WARNING: 外网连通性检查失败"
        return 1
    fi
}

# 主检查函数
main_check() {
    local exit_code=0

    # 主判据：仅以 /health 成功作为健康通过
    if ! check_http_health; then
        exit_code=1
    fi

    # 辅助检查：仅记录日志，不影响主判据结果
    check_process || true
    check_ports || true

    # 可选检查项（失败不影响主要判断，但会记录日志）
    check_proxy_function || true
    check_external_connectivity || true

    if [ $exit_code -eq 0 ]; then
        log_message "INFO: 服务健康检查通过（/health）"
    else
        log_message "ERROR: 服务健康检查失败（/health）"
    fi

    return $exit_code
}

# 清理旧日志（保留最近100行）
cleanup_logs() {
    if [ -f "$LOG_FILE" ] && [ $(wc -l < "$LOG_FILE") -gt 100 ]; then
        tail -n 100 "$LOG_FILE" > "${LOG_FILE}.tmp" && mv "${LOG_FILE}.tmp" "$LOG_FILE"
    fi
}

# 脚本入口
if [ "${BASH_SOURCE[0]}" == "${0}" ]; then
    # 清理日志
    cleanup_logs
    
    # 执行主检查
    main_check
    exit_code=$?
    
    # 根据检查结果退出
    exit $exit_code
fi
