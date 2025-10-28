#!/bin/bash
# 说明: 单独启动 Livox ROS Driver
# 作者: 系统管理员
# 版本: v1.1 (jgc服务器适配版)
# 日期: 2025-10-15

# 加载 ROS 环境（必须在使用任何ROS命令之前）
source /opt/ros/noetic/setup.bash
source ~/catkin_ws/devel/setup.bash

echo "=========================================="
echo "    Livox ROS Driver 启动脚本"
echo "=========================================="
echo ""

# 检查 ROS Master 是否运行
echo "===== 1. 检查 ROS Master ====="
if ! ps aux | grep rosmaster | grep -v grep > /dev/null; then
    echo "⚠️  ROS Master 未运行，正在启动..."
    roscore > /tmp/roscore.log 2>&1 &
    sleep 5

    if ps aux | grep rosmaster | grep -v grep > /dev/null; then
        echo "✅ ROS Master 启动成功"
    else
        echo "❌ ROS Master 启动失败，请检查日志: /tmp/roscore.log"
        exit 1
    fi
else
    echo "✅ ROS Master 已在运行"
fi

echo ""
echo "===== 2. 检查硬同步配置 ====="
echo "ℹ️  jgc服务器使用硬同步（通过PPS信号线）"
echo "✅ 硬同步无需软件配置，跳过PTP检查"

echo ""
echo "===== 3. 检查网络连接 ====="
if ping -c 2 -W 2 192.168.2.108 > /dev/null 2>&1; then
    echo "✅ Livox Avia 网络连通 (192.168.2.108)"
else
    echo "❌ Livox Avia 无法连接 (192.168.2.108)"
    echo "    请检查:"
    echo "    1. 设备是否开机"
    echo "    2. 网络配置: ip addr show enp89s0"
    echo "    3. 静态IP是否配置: 应为 192.168.2.1/24"
    echo "    4. 网线连接"
    echo ""
    echo "    如果网络未配置，运行: bash ~/setup_livox_network_with_sudo.sh"
    exit 1
fi

echo ""
echo "===== 4. 停止旧的 Livox Driver 进程 ====="
if ps aux | grep livox_ros_driver_node | grep -v grep > /dev/null; then
    echo "⚠️  检测到旧进程，正在停止..."
    killall -9 livox_ros_driver_node 2>/dev/null
    killall -9 roslaunch 2>/dev/null
    sleep 2
    echo "✅ 旧进程已清理"
fi

echo ""
echo "===== 5. 启动 Livox ROS Driver ====="
roslaunch livox_ros_driver livox_lidar_msg.launch > /tmp/livox_driver.log 2>&1 &
LIVOX_PID=$!
echo "等待 Livox Driver 初始化..."
echo "正在连接 Livox Avia (192.168.2.108)..."
sleep 15

echo ""
echo "===== 6. 验证启动状态 ====="

# 检查进程
if ps aux | grep livox_ros_driver_node | grep -v grep > /dev/null; then
    LIVOX_PID=$(ps aux | grep livox_ros_driver_node | grep -v grep | awk '{print $2}' | head -1)
    echo "✅ Livox Driver 运行中 (PID: $LIVOX_PID)"
else
    echo "❌ Livox Driver 启动失败"
    echo "    查看日志: tail -50 /tmp/livox_driver.log"
    exit 1
fi

# 检查设备连接
if grep "broadcast code: 3JEDN8M00186081" /tmp/livox_driver.log > /dev/null 2>&1; then
    echo "✅ Livox Avia 设备已检测到 (Broadcast: 3JEDN8M00186081)"
else
    echo "⚠️  未检测到设备，可能需要更多时间..."
    echo "    查看日志: tail -30 /tmp/livox_driver.log | grep broadcast"
fi

# 检查时间同步模式
if grep "timestamp_type\[1\]" /tmp/livox_driver.log > /dev/null 2>&1; then
    echo "✅ 硬同步已启用 (timestamp_type=1)"
    TIMESTAMP_LINE=$(grep "timestamp_type\[1\]" /tmp/livox_driver.log | tail -1)
    echo "    $TIMESTAMP_LINE"
else
    if grep "timestamp_type\[0\]" /tmp/livox_driver.log > /dev/null 2>&1; then
        echo "⚠️  时间同步未启用 (timestamp_type=0)"
        echo "    配置文件: ~/catkin_ws/src/livox_ros_driver/config/livox_lidar_config.json"
        echo "    确认 enable_timesync: true"
    else
        echo "ℹ️  等待设备连接和同步，稍后检查日志确认"
    fi
fi

# 检查 ROS 话题
sleep 2
TOPICS=$(rostopic list 2>/dev/null | grep livox)
if [ -n "$TOPICS" ]; then
    echo "✅ ROS 话题正常发布"
    echo "$TOPICS" | sed 's/^/    /'

    # 检查话题数据
    echo ""
    echo "===== 7. 检查数据流 ====="
    echo "正在检查 /livox/lidar 话题..."
    LIDAR_INFO=$(timeout 3 rostopic hz /livox/lidar 2>&1 | head -5)
    if echo "$LIDAR_INFO" | grep -q "average rate"; then
        echo "✅ 点云数据正常发布"
        echo "$LIDAR_INFO" | grep "average rate" | sed 's/^/    /'
    else
        echo "⚠️  未检测到点云数据，可能需要更多初始化时间"
    fi
else
    echo "⚠️  未检测到 ROS 话题，可能需要更多时间初始化"
    echo "    等待5秒后再次检查..."
    sleep 5
    rostopic list | grep livox | sed 's/^/    /'
fi

echo ""
echo "===== ✅ Livox Driver 启动完成 ====="
echo ""
echo "📁 日志文件位置:"
echo "  - Livox Driver:  /tmp/livox_driver.log"
echo "  - ROS Master:    /tmp/roscore.log"
echo ""
echo "📊 监控命令:"
echo "  - 查看实时日志:  tail -f /tmp/livox_driver.log | grep -v \"Open  fail\""
echo "  - 检查话题频率:  rostopic hz /livox/lidar"
echo "  - 检查 IMU 频率: rostopic hz /livox/imu"
echo "  - 查看点云数据:  rostopic echo /livox/lidar -n 1"
echo "  - 查看话题信息:  rostopic info /livox/lidar"
echo ""
echo "🛑 停止服务:      ./stop_livox_only.sh"
echo "=========================================="
