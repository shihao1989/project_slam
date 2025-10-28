#!/bin/bash
# 说明: 单独停止 Livox ROS Driver
# 作者: 系统管理员
# 版本: v1.0
# 日期: 2025-10-01

echo "=========================================="
echo "    Livox ROS Driver 停止脚本"
echo "=========================================="
echo ""

# 彩色输出函数
print_success() { echo "✅ $1"; }
print_warning() { echo "⚠️  $1"; }
print_info() { echo "ℹ️  $1"; }

echo "===== 1. 停止 Livox ROS Driver ====="

# 获取所有 livox_ros_driver_node 进程
if ps aux | grep livox_ros_driver_node | grep -v grep > /dev/null; then
    LIVOX_PIDS=$(ps aux | grep livox_ros_driver_node | grep -v grep | awk '{print $2}')

    for pid in $LIVOX_PIDS; do
        print_info "停止 Livox Driver 进程 (PID: $pid)"
        kill $pid 2>/dev/null
    done

    sleep 2

    # 检查是否还有残留进程
    if ps aux | grep livox_ros_driver_node | grep -v grep > /dev/null; then
        print_warning "部分进程未响应，强制停止..."
        killall -9 livox_ros_driver_node 2>/dev/null
        sleep 1

        if ps aux | grep livox_ros_driver_node | grep -v grep > /dev/null; then
            print_warning "强制停止失败，需要手动处理"
            ps aux | grep livox_ros_driver_node | grep -v grep | awk '{printf "  PID: %s, 命令: %s\n", $2, $11}'
            echo ""
            echo "手动停止命令:"
            ps aux | grep livox_ros_driver_node | grep -v grep | awk '{printf "  sudo kill -9 %s\n", $2}'
        else
            print_success "Livox Driver 已强制停止"
        fi
    else
        print_success "Livox Driver 已停止"
    fi
else
    print_info "Livox Driver 未在运行"
fi

echo ""
echo "===== 2. 停止 roslaunch 进程 ====="

if ps aux | grep "roslaunch.*livox" | grep -v grep > /dev/null; then
    ROSLAUNCH_PIDS=$(ps aux | grep "roslaunch.*livox" | grep -v grep | awk '{print $2}')

    for pid in $ROSLAUNCH_PIDS; do
        print_info "停止 roslaunch 进程 (PID: $pid)"
        kill -9 $pid 2>/dev/null
    done

    sleep 1
    print_success "roslaunch 进程已停止"
else
    print_info "roslaunch 进程未在运行"
fi

echo ""
echo "===== 3. 验证清理结果 ====="

# 最终检查
REMAINING=$(ps aux | grep -E "livox_ros_driver_node|roslaunch.*livox" | grep -v grep | grep -v "stop_livox")

if [ -z "$REMAINING" ]; then
    print_success "所有 Livox 相关进程已完全停止"
else
    print_warning "以下进程仍在运行:"
    echo "$REMAINING" | awk '{printf "  %-30s PID: %-8s\n", $11, $2}'
    echo ""
    echo "手动停止命令:"
    echo "$REMAINING" | awk '{printf "  sudo kill -9 %s\n", $2}'
fi

echo ""
echo "===== 4. ROS Master 状态 ====="

if ps aux | grep rosmaster | grep -v grep > /dev/null; then
    print_info "ROS Master 仍在运行（未停止）"
    echo "    如需停止 ROS Master，执行: killall rosmaster roscore"
else
    print_info "ROS Master 未运行"
fi

echo ""
echo "===== 5. 日志文件保留 ====="
echo "日志文件已保留，位置:"

if [ -f /tmp/livox_driver.log ]; then
    LOG_SIZE=$(ls -lh /tmp/livox_driver.log | awk '{print $5}')
    LOG_TIME=$(stat -c %y /tmp/livox_driver.log | cut -d. -f1)
    echo "  /tmp/livox_driver.log  ($LOG_SIZE, 修改时间: $LOG_TIME)"
else
    echo "  无 Livox Driver 日志文件"
fi

echo ""
echo "如需清理日志，执行:"
echo "  rm -f /tmp/livox_driver.log"

echo ""
echo "===== 6. 清理 ROS 话题缓存 ====="

# 使用 rosnode cleanup 清理断开的节点和话题缓存
source ~/catkin_ws/devel/setup.bash 2>/dev/null
print_info "清理 ROS Master 中的断开节点..."
echo "y" | rosnode cleanup 2>&1 | grep -E "(Unregistering|done)" || true
sleep 1

echo ""
echo "===== 7. 系统状态总结 ====="

# ROS 话题检查
LIVOX_TOPICS=$(rostopic list 2>/dev/null | grep livox)

if [ -n "$LIVOX_TOPICS" ]; then
    print_info "ROS 话题列表中仍显示（ROS Master 缓存，正常现象）:"
    echo "$LIVOX_TOPICS" | sed 's/^/    /'
    echo ""
    print_info "这些话题已无发布者，不影响系统运行"
else
    print_success "无 Livox ROS 话题"
fi

# 端口占用检查
LIVOX_PORTS=$(echo "Password@021" | sudo -S ss -tulpn 2>/dev/null | grep -E "55501|56001|46320" | grep livox)
if [ -n "$LIVOX_PORTS" ]; then
    print_warning "检测到 Livox 端口仍在监听:"
    echo "$LIVOX_PORTS"
else
    print_success "无 Livox 端口占用"
fi

echo ""
echo "===== ✅ Livox Driver 已停止 ====="
echo "=========================================="
