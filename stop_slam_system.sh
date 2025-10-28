#!/bin/bash
# 说明: 安全关闭 SLAM 系统所有服务（增强版）
# 作者: 系统管理员
# 版本: v2.0
# 日期: 2025-09-30

echo "=========================================="
echo "    Livox Avia SLAM 系统关闭脚本"
echo "=========================================="
echo ""

# 彩色输出函数
print_success() { echo "✅ $1"; }
print_warning() { echo "⚠️  $1"; }
print_info() { echo "ℹ️  $1"; }

# 停止进程函数（温和 -> 强制）
stop_process() {
    local process_name=$1
    local search_pattern=$2
    local display_name=$3

    if ps aux | grep "$search_pattern" | grep -v grep > /dev/null; then
        # 第一次尝试：温和停止
        killall "$process_name" 2>/dev/null
        sleep 2

        # 检查是否还在运行
        if ps aux | grep "$search_pattern" | grep -v grep > /dev/null; then
            print_warning "$display_name 未响应，尝试强制停止..."
            killall -9 "$process_name" 2>/dev/null
            sleep 1

            # 最终检查
            if ps aux | grep "$search_pattern" | grep -v grep > /dev/null; then
                print_warning "$display_name 强制停止失败，需要手动处理"
                return 1
            else
                print_success "$display_name 已强制停止"
                return 0
            fi
        else
            print_success "$display_name 已停止"
            return 0
        fi
    else
        print_info "$display_name 未在运行"
        return 0
    fi
}

echo "===== 1. 停止 FAST-LIO ====="
stop_process "fastlio_mapping" "fastlio_mapping" "FAST-LIO"

echo ""
echo "===== 2. 停止 Livox Driver ====="
# 停止 livox_ros_driver_node 进程
if ps aux | grep "livox_ros_driver_node" | grep -v grep > /dev/null; then
    LIVOX_PIDS=$(ps aux | grep "livox_ros_driver_node" | grep -v grep | awk '{print $2}')
    for pid in $LIVOX_PIDS; do
        print_info "停止 Livox Driver 进程 (PID: $pid)"
        kill $pid 2>/dev/null
    done
    sleep 2

    # 检查是否还有残留
    if ps aux | grep "livox_ros_driver_node" | grep -v grep > /dev/null; then
        print_warning "部分进程未响应，强制停止..."
        killall -9 livox_ros_driver_node 2>/dev/null
        sleep 1
    fi
fi

# 停止 roslaunch 相关进程
if ps aux | grep "roslaunch.*livox" | grep -v grep > /dev/null; then
    ROSLAUNCH_PIDS=$(ps aux | grep "roslaunch.*livox" | grep -v grep | awk '{print $2}')
    for pid in $ROSLAUNCH_PIDS; do
        print_info "停止 roslaunch 进程 (PID: $pid)"
        kill -9 $pid 2>/dev/null
    done
    sleep 1
fi

if ! ps aux | grep "livox" | grep -v grep | grep -v "stop_slam" > /dev/null; then
    print_success "Livox Driver 已完全停止"
else
    print_warning "Livox Driver 可能有残留进程"
fi

echo ""
echo "===== 3. 停止 ROS Master ====="
# 停止 rosmaster 和 roscore
if ps aux | grep -E "rosmaster|roscore" | grep -v grep > /dev/null; then
    print_info "停止 ROS Master..."
    killall rosmaster roscore 2>/dev/null
    sleep 2

    # 强制停止残留
    if ps aux | grep -E "rosmaster|roscore" | grep -v grep > /dev/null; then
        print_warning "ROS Master 未响应，强制停止..."
        killall -9 rosmaster roscore 2>/dev/null
        pkill -9 -f "rosmaster|roscore" 2>/dev/null
        sleep 1
    fi

    if ! ps aux | grep -E "rosmaster|roscore" | grep -v grep > /dev/null; then
        print_success "ROS Master 已停止"
    else
        print_warning "ROS Master 可能有残留进程"
    fi
else
    print_info "ROS Master 未在运行"
fi

echo ""
echo "===== 4. 停止 PTP 服务 (VLAN 201) ====="
# 只停止 VLAN 201 的 PTP 服务（保留 VLAN 101 的 RSlidar PTP）
if ps aux | grep -E "ptp4l.*201" | grep -v grep > /dev/null; then
    PTP_PIDS=$(ps aux | grep -E "ptp4l.*201" | grep -v grep | awk '{print $2}')
    for pid in $PTP_PIDS; do
        print_info "停止 PTP 服务 (VLAN 201, PID: $pid)"
        echo "Password@021" | sudo -S kill $pid 2>/dev/null
    done
    sleep 1

    # 验证是否停止
    if ps aux | grep -E "ptp4l.*201" | grep -v grep > /dev/null; then
        print_warning "PTP 服务未响应，强制停止..."
        echo "Password@021" | sudo -S killall -9 ptp4l 2>/dev/null
        sleep 1
    fi

    if ! ps aux | grep -E "ptp4l.*201" | grep -v grep > /dev/null; then
        print_success "PTP 服务 (VLAN 201) 已停止"
    else
        print_warning "PTP 服务可能有残留进程"
    fi
else
    print_info "PTP 服务 (VLAN 201) 未在运行"
fi

echo ""
echo "===== 5. 全面验证进程清理 ====="
# 第一次检查
RUNNING_PROCESSES=$(ps aux | grep -E "fastlio_mapping|livox_ros_driver_node|roslaunch.*livox|rosmaster|roscore" | grep -v grep | grep -v "stop_slam")

if [ -n "$RUNNING_PROCESSES" ]; then
    print_warning "检测到残留进程，正在清理..."
    echo ""
    echo "$RUNNING_PROCESSES" | awk '{printf "  %-30s PID: %-8s CPU: %5s%%\n", $11, $2, $3}'
    echo ""

    # 获取所有残留进程的 PID
    PIDS_TO_KILL=$(echo "$RUNNING_PROCESSES" | awk '{print $2}')

    print_info "执行最终清理..."
    for pid in $PIDS_TO_KILL; do
        kill -9 $pid 2>/dev/null
        echo "  - 强制停止进程 PID: $pid"
    done
    sleep 2

    # 最终验证
    FINAL_CHECK=$(ps aux | grep -E "fastlio_mapping|livox_ros_driver_node|roslaunch.*livox|rosmaster|roscore" | grep -v grep | grep -v "stop_slam")

    if [ -z "$FINAL_CHECK" ]; then
        print_success "所有残留进程已清理完毕"
    else
        print_warning "以下进程仍在运行，请手动处理:"
        echo "$FINAL_CHECK" | awk '{printf "  %-30s PID: %-8s\n", $11, $2}'
        echo ""
        echo "手动停止命令:"
        echo "$FINAL_CHECK" | awk '{printf "  sudo kill -9 %s\n", $2}'
    fi
else
    print_success "所有服务已完全停止"
fi

echo ""
echo "===== 6. 日志文件保留 ====="
echo "日志文件已保留，位置:"
if ls /tmp/ptp4l.log /tmp/roscore.log /tmp/livox_driver.log /tmp/fast_lio.log 2>/dev/null 1>&2; then
    ls -lh /tmp/ptp4l.log /tmp/roscore.log /tmp/livox_driver.log /tmp/fast_lio.log 2>/dev/null | \
      awk '{printf "  %s  (%s, 修改时间: %s %s)\n", $9, $5, $6, $7}'
else
    echo "  无日志文件"
fi

echo ""
echo "如需清理日志，执行:"
echo "  rm -f /tmp/ptp4l.log /tmp/roscore.log /tmp/livox_driver.log /tmp/fast_lio.log"

echo ""
echo "===== 7. 系统状态总结 ====="
echo "运行中的相关进程:"
REMAINING=$(ps aux | grep -E "ptp4l|ros|livox|fastlio" | grep -v grep | grep -v "stop_slam")
if [ -z "$REMAINING" ]; then
    print_success "无相关进程运行"
else
    echo "$REMAINING" | awk '{printf "  %-30s PID: %-8s CPU: %5s%%\n", $11, $2, $3}'
fi

echo ""
echo "===== ✅ 系统关闭完成 ====="
echo "=========================================="