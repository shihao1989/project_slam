#!/bin/bash
# 说明: FAST-LIO-SAM 系统完整启动脚本
# 作者: Claude Code AI Assistant
# 版本: v2.0 - 集成 Livox Avia 完整连接流程
# 日期: 2025-10-24

set -e  # 遇到错误立即退出

echo "=========================================="
echo "  FAST-LIO-SAM 系统启动 (Livox Avia)"
echo "=========================================="
echo ""

echo "===== 1. 检查网络接口和 PTP ====="
# 自动检测正确的网络接口
LIVOX_INTERFACE=$(ip route | grep "192.168.2.0/24" | awk '{print $3}')
if [ -z "$LIVOX_INTERFACE" ]; then
    echo "❌ 未找到 Livox 网络接口 (192.168.2.0/24)"
    echo "   请确认 Livox Avia 已连接到网络"
    exit 1
fi
echo "✅ 检测到 Livox 网络接口: $LIVOX_INTERFACE"

# 尝试启动 PTP（如果失败不中断）
echo "尝试启动 PTP 主时钟 (在 $LIVOX_INTERFACE 上)..."
if command -v ptp4l > /dev/null 2>&1; then
    echo "1qaz2wsx" | sudo -S ptp4l -i $LIVOX_INTERFACE -l 6 -m > /tmp/ptp4l.log 2>&1 &
    PTP_PID=$!
    sleep 3

    if ps aux | grep "ptp4l.*$LIVOX_INTERFACE" | grep -v grep > /dev/null; then
        echo "✅ PTP 启动成功 (PID: $PTP_PID)"
        PTP_ENABLED=true
    else
        echo "⚠️  PTP 启动失败，继续使用主机时间戳"
        echo "   (这可能影响 IMU-LiDAR 时间同步精度)"
        PTP_ENABLED=false
    fi
else
    echo "⚠️  ptp4l 未安装，跳过 PTP 同步"
    echo "   系统将使用主机时间戳（可能影响精度）"
    PTP_ENABLED=false
fi

echo ""
echo "===== 2. 启动 ROS Master ====="
if ! ps aux | grep rosmaster | grep -v grep > /dev/null; then
    roscore > /tmp/roscore.log 2>&1 &
    ROS_PID=$!
    sleep 5
    echo "✅ ROS Master 启动成功 (PID: $ROS_PID)"
else
    echo "✅ ROS Master 已在运行"
fi

echo ""
echo "===== 3. 启动 Livox Driver ====="
source ~/catkin_ws/devel/setup.bash
roslaunch livox_ros_driver livox_lidar_msg.launch > /tmp/livox_driver.log 2>&1 &
LIVOX_PID=$!
echo "等待 Livox Driver 初始化..."
echo "正在连接 Livox Avia (192.168.2.108)..."
sleep 15

echo "===== 4. 验证 timestamp_type ====="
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
            echo "    继续启动（可能影响时间同步精度）..."
        fi
    else
        echo "    Livox Avia 设备未连接，请检查："
        echo "    1. 设备是否开机"
        echo "    2. 网络连接: ping 192.168.2.108"
        echo "    3. 日志文件: /tmp/livox_driver.log"
        echo ""
        echo "❌ 无法继续，请解决 Livox 连接问题后重试"
        exit 1
    fi
fi

echo ""
echo "===== 5. 验证 ROS 话题 ====="
sleep 3
if rostopic list | grep -q "/livox/lidar"; then
    echo "✅ Livox 话题已发布:"
    rostopic list | grep "/livox/" | while read topic; do
        echo "    $topic"
    done
else
    echo "⚠️  警告: 未检测到 Livox 话题"
    echo "    继续启动，但可能无法正常工作"
fi

echo ""
echo "===== 6. 启动 FAST-LIO-SAM ====="
source /home/jgc/fast_lio_sam_ws/devel/setup.bash

# 选择启动文件
if [ -f "/home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/launch/run_avia.launch" ]; then
    echo "✅ 使用自定义 Avia launch 文件"
    LAUNCH_FILE="run_avia.launch"
else
    echo "✅ 使用默认 launch 文件"
    LAUNCH_FILE="run.launch"
fi

# 启动 FAST-LIO-SAM
roslaunch fast_lio_sam $LAUNCH_FILE > /tmp/fast_lio_sam.log 2>&1 &
FASTLIOSAM_PID=$!
sleep 5
echo "✅ FAST-LIO-SAM 启动成功 (PID: $FASTLIOSAM_PID)"

echo ""
echo "===== 7. 最终状态检查 ====="
echo "运行中的进程:"
ps aux | grep -E "ptp4l|rosmaster|livox|fastlio|fast_lio_sam" | grep -v grep | awk '{printf "  %-35s PID: %-8s CPU: %5s%%\n", $11, $2, $3}'

echo ""
echo "===== 8. 验证数据流 ====="
sleep 3
echo "正在检查话题数据..."

# 检查 FAST-LIO 输出
if rostopic list | grep -q "/Odometry"; then
    echo "✅ FAST-LIO 里程计: /Odometry"
else
    echo "⚠️  FAST-LIO 里程计未就绪"
fi

if rostopic list | grep -q "/cloud_registered"; then
    echo "✅ FAST-LIO 点云: /cloud_registered"
else
    echo "⚠️  FAST-LIO 点云未就绪"
fi

# 检查 FAST-LIO-SAM 输出
if rostopic list | grep -q "/corrected_path"; then
    echo "✅ FAST-LIO-SAM 优化轨迹: /corrected_path"
else
    echo "⚠️  FAST-LIO-SAM 优化轨迹未就绪（需要等待关键帧生成）"
fi

echo ""
echo "===== ✅ 系统启动完成 ====="
echo ""
echo "📁 日志文件位置:"
echo "  - PTP 主时钟:        /tmp/ptp4l.log"
echo "  - ROS Master:        /tmp/roscore.log"
echo "  - Livox Driver:      /tmp/livox_driver.log"
echo "  - FAST-LIO-SAM:      /tmp/fast_lio_sam.log"
echo ""
echo "📊 监控命令:"
echo "  - 实时日志:          tail -f /tmp/fast_lio_sam.log"
echo "  - 系统状态:          ./check_slam_status.sh"
echo "  - 话题列表:          rostopic list"
echo "  - 话题频率:          rostopic hz /Odometry"
echo "  - 回环检测:          rostopic echo /loop_detection"
echo ""
echo "🎯 RViz 可视化:"
echo "  - 启动 RViz:         rviz -d /home/jgc/fast_lio_sam_ws/src/FAST-LIO-SAM/fast_lio_sam/config/sam_rviz.rviz"
echo ""
echo "💾 保存地图:"
echo "  - 触发保存:          rostopic pub /save_dir std_msgs/String 'data: \"/home/jgc/maps\"' --once"
echo ""
echo "🛑 停止系统:          ./stop_fast_lio_sam.sh"
echo "=========================================="
echo ""
echo "提示: 移动机器人/传感器开始建图，系统会自动进行："
echo "  1. 关键帧提取（每移动 1.5m）"
echo "  2. 回环检测（搜索半径 35m）"
echo "  3. 位姿图优化（使用 GTSAM iSAM2）"
echo "=========================================="
