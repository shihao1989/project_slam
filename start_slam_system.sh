#!/bin/bash
# 说明: SLAM 系统完整启动脚本
# 作者: 系统管理员
# 版本: v1.0
# 日期: 2025-09-30

set -e  # 遇到错误立即退出

echo "=========================================="
echo "    Livox Avia SLAM 系统启动脚本"
echo "=========================================="
echo ""

echo "===== 1. 启动 PTP 主时钟 ====="
echo "Password@021" | sudo -S ptp4l -i ens49f1.201 -l 6 -m > /tmp/ptp4l.log 2>&1 &
PTP_PID=$!
sleep 3

echo "===== 2. 验证 PTP 状态 ====="
if ps aux | grep -E "ptp4l.*201" | grep -v grep > /dev/null; then
    echo "✅ PTP 启动成功 (PID: $PTP_PID)"
else
    echo "❌ PTP 启动失败"
    exit 1
fi

echo ""
echo "===== 3. 启动 ROS Master ====="
if ! ps aux | grep rosmaster | grep -v grep > /dev/null; then
    roscore > /tmp/roscore.log 2>&1 &
    ROS_PID=$!
    sleep 5
    echo "✅ ROS Master 启动成功 (PID: $ROS_PID)"
else
    echo "✅ ROS Master 已在运行"
fi

echo ""
echo "===== 4. 启动 Livox Driver ====="
source ~/catkin_ws/devel/setup.bash
roslaunch livox_ros_driver livox_lidar_msg.launch > /tmp/livox_driver.log 2>&1 &
LIVOX_PID=$!
echo "等待 Livox Driver 初始化..."
echo "正在连接 Livox Avia (192.168.2.108)..."
sleep 15

echo "===== 5. 验证 timestamp_type ====="
if grep "timestamp_type\[1\]" /tmp/livox_driver.log > /dev/null; then
    echo "✅ PTP 时间同步已启用 (timestamp_type=1)"
    LIVOX_INFO=$(grep "timestamp_type\[1\]" /tmp/livox_driver.log | tail -1)
    echo "    $LIVOX_INFO"
else
    echo "⚠️  警告: 未检测到 PTP 同步"
    if grep "broadcast" /tmp/livox_driver.log | grep -q "3JEDN8M00186081"; then
        echo "    设备已检测到，但可能需要更多时间同步"
        echo "    等待额外 5 秒..."
        sleep 5
        if grep "timestamp_type\[1\]" /tmp/livox_driver.log > /dev/null; then
            echo "✅ PTP 时间同步已启用 (timestamp_type=1)"
        else
            echo "⚠️  请检查配置: ~/catkin_ws/src/livox_ros_driver/livox_ros_driver/config/livox_lidar_config.json"
        fi
    else
        echo "    Livox Avia 设备未连接，请检查："
        echo "    1. 设备是否开机"
        echo "    2. 网络连接: ping 192.168.2.108"
        echo "    3. 日志文件: /tmp/livox_driver.log"
    fi
fi

echo ""
echo "===== 6. 启动 FAST-LIO ====="
roslaunch fast_lio mapping_avia.launch rviz:=false > /tmp/fast_lio.log 2>&1 &
FASTLIO_PID=$!
sleep 5
echo "✅ FAST-LIO 启动成功 (PID: $FASTLIO_PID)"

echo ""
echo "===== 7. 最终状态检查 ====="
echo "运行中的进程:"
ps aux | grep -E "ptp4l|rosmaster|livox|fastlio" | grep -v grep | awk '{printf "  %-25s PID: %-8s CPU: %5s%%\n", $11, $2, $3}'

echo ""
echo "===== ✅ 系统启动完成 ====="
echo ""
echo "📁 日志文件位置:"
echo "  - PTP 主时钟:    /tmp/ptp4l.log"
echo "  - ROS Master:    /tmp/roscore.log"
echo "  - Livox Driver:  /tmp/livox_driver.log"
echo "  - FAST-LIO:      /tmp/fast_lio.log"
echo ""
echo "📊 监控命令:"
echo "  - 查看实时日志:  tail -f /tmp/fast_lio.log"
echo "  - 检查系统状态:  ./check_slam_status.sh"
echo "  - 查看点云数量:  ls ~/catkin_ws/src/FAST_LIO/PCD/scans_*.pcd | wc -l"
echo ""
echo "🛑 停止系统:      ./stop_slam_system.sh"
echo "=========================================="