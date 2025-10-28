#!/bin/bash
# 完整SLAM系统启动脚本 (FAST-LIO + hdl_graph_slam)
# 版本: v2.0 - 增加地图生成验证

set -e
echo "=========================================="
echo "  完整SLAM系统启动 v2.0"
echo "  FAST-LIO + hdl_graph_slam + 地图验证"
echo "=========================================="
echo ""

SLAM_MODE=${1:-"indoor"}  # indoor 或 outdoor
echo "📋 SLAM模式: $SLAM_MODE"
echo ""

# ===== 1. 启动 PTP 主时钟 =====
echo "===== 1. 启动 PTP 主时钟 ====="
if ps aux | grep "ptp4l" | grep -v grep > /dev/null; then
    echo "⚠️  PTP 已在运行"
else
    echo "1qaz2wsx" | sudo -S ptp4l -i enp89s0 -l 6 -m > /tmp/ptp4l.log 2>&1 &
    sleep 3
    echo "✅ PTP 启动成功 (直连接口 enp89s0)"
fi

# ===== 2. 启动 ROS Master =====
echo ""
echo "===== 2. 启动 ROS Master ====="
if ! ps aux | grep rosmaster | grep -v grep > /dev/null; then
    roscore > /tmp/roscore.log 2>&1 &
    sleep 5
    echo "✅ ROS Master 启动成功"
else
    echo "✅ ROS Master 已在运行"
fi

# ===== 3. 启动 Livox Driver =====
echo ""
echo "===== 3. 启动 Livox Driver ====="
if ps aux | grep livox_ros_driver_node | grep -v grep > /dev/null; then
    echo "⚠️  Livox Driver 已在运行"
else
    source ~/catkin_ws/devel/setup.bash
    roslaunch livox_ros_driver livox_lidar_msg.launch > /tmp/livox_driver.log 2>&1 &
    echo "等待 Livox Driver 初始化 (15秒)..."
    sleep 15

    if grep "timestamp_type\[1\]" /tmp/livox_driver.log > /dev/null; then
        echo "✅ PTP 时间同步已启用"
    else
        echo "⚠️  PTP 同步未检测到"
    fi
fi

# ===== 4. 启动 FAST-LIO =====
echo ""
echo "===== 4. 启动 FAST-LIO 前端 ====="
if ps aux | grep fastlio_mapping | grep -v grep > /dev/null; then
    echo "⚠️  FAST-LIO 已在运行"
else
    roslaunch fast_lio mapping_avia.launch rviz:=false > /tmp/fast_lio.log 2>&1 &
    sleep 8
    echo "✅ FAST-LIO 启动成功"
fi

# ===== 5. 验证 FAST-LIO Topics =====
echo ""
echo "===== 5. 验证 FAST-LIO Topics ====="
sleep 5
if rostopic list | grep -q "/cloud_registered"; then
    echo "✅ /cloud_registered 已发布"
else
    echo "❌ /cloud_registered 未找到"
    exit 1
fi

# ===== 6. 启动 hdl_graph_slam 后端 =====
echo ""
echo "===== 6. 启动 hdl_graph_slam 后端 ($SLAM_MODE) ====="
if ps aux | grep hdl_graph_slam_nodelet | grep -v grep > /dev/null; then
    echo "⚠️  hdl_graph_slam 已在运行"
else
    source ~/slam_ws/devel/setup.bash

    if [ "$SLAM_MODE" = "outdoor" ]; then
        LAUNCH_FILE="hdl_fastlio_outdoor_standard.launch"
    else
        LAUNCH_FILE="hdl_fastlio_indoor_standard.launch"
    fi

    echo "📋 使用配置: $LAUNCH_FILE"
    nohup roslaunch hdl_graph_slam $LAUNCH_FILE > /tmp/hdl_graph_slam.log 2>&1 &
    echo "等待 hdl_graph_slam 初始化 (10秒)..."
    sleep 10

    # 验证所有nodelets
    NODES_OK=0
    for node in "prefiltering_nodelet" "scan_matching_odometry_nodelet" "floor_detection_nodelet" "hdl_graph_slam_nodelet"; do
        if rosnode list 2>/dev/null | grep -q "$node"; then
            echo "  ✅ $node"
            ((NODES_OK++))
        else
            echo "  ❌ $node 未启动"
        fi
    done

    if [ $NODES_OK -eq 4 ]; then
        echo "✅ hdl_graph_slam 所有节点启动成功"
    else
        echo "❌ 部分节点启动失败，检查日志: /tmp/hdl_graph_slam.log"
        exit 1
    fi
fi

# ===== 7. 验证地图生成 =====
echo ""
echo "===== 7. 验证地图生成 ====="
sleep 5

# 检查hdl_graph_slam topics
if rostopic list | grep -q "/hdl_graph_slam/map_points"; then
    echo "✅ /hdl_graph_slam/map_points topic 存在"

    # 检查topic是否真的在发布数据
    echo "   检查地图点云数据..."
    timeout 10 rostopic echo /hdl_graph_slam/map_points -n 1 > /tmp/map_check.txt 2>&1 &
    ECHO_PID=$!
    sleep 10

    if grep -q "header:" /tmp/map_check.txt 2>/dev/null; then
        echo "✅ 地图点云正在生成"

        # 获取地图点数
        if grep -q "width:" /tmp/map_check.txt; then
            MAP_WIDTH=$(grep "width:" /tmp/map_check.txt | head -1 | awk '{print $2}')
            echo "   当前地图点数: $MAP_WIDTH"
        fi
    else
        echo "⚠️  地图点云暂未生成 (机器人可能静止)"
        echo "   提示: 移动机器人触发关键帧后将开始生成地图"
    fi
    rm -f /tmp/map_check.txt
else
    echo "⚠️  /hdl_graph_slam/map_points topic 未找到"
fi

# 检查odom_hdl
if rostopic list | grep -q "/odom_hdl"; then
    echo "✅ /odom_hdl 里程计已发布"
else
    echo "⚠️  /odom_hdl 未找到"
fi

# 检查FAST-LIO生成的PCD文件
SCAN_COUNT=$(ls ~/catkin_ws/src/FAST_LIO/PCD/scans_*.pcd 2>/dev/null | wc -l)
if [ $SCAN_COUNT -gt 0 ]; then
    echo "✅ FAST-LIO已采集 $SCAN_COUNT 个点云扫描"
else
    echo "⚠️  未找到FAST-LIO点云文件"
fi

# ===== 8. 最终状态检查 =====
echo ""
echo "===== 8. 系统运行状态 ====="
echo "运行中的进程:"
ps aux | grep -E "ptp4l|rosmaster|livox|fastlio|prefiltering|scan_matching|floor_detection|hdl_graph_slam" | grep -v grep | awk '{printf "  %-40s PID:%-8s CPU:%5s%%\n", $11, $2, $3}'

# ===== 完成 =====
echo ""
echo "=========================================="
echo "✅ 完整SLAM系统启动完成！"
echo "=========================================="
echo ""
echo "📁 日志文件:"
echo "  - PTP:             /tmp/ptp4l.log"
echo "  - ROS Master:      /tmp/roscore.log"
echo "  - Livox Driver:    /tmp/livox_driver.log"
echo "  - FAST-LIO:        /tmp/fast_lio.log"
echo "  - hdl_graph_slam:  /tmp/hdl_graph_slam.log"
echo ""
echo "📊 实时监控:"
echo "  - FAST-LIO日志:         tail -f /tmp/fast_lio.log"
echo "  - hdl_graph_slam日志:   tail -f /tmp/hdl_graph_slam.log"
echo "  - 系统状态:             ./check_slam_status.sh"
echo "  - 地图生成状态:         ./check_map_generation.sh"
echo ""
echo "🗺️  查看地图:"
echo "  - 监控地图点云:    rostopic hz /hdl_graph_slam/map_points"
echo "  - 查看里程计:      rostopic echo /odom_hdl"
echo "  - 可视化地图:      rviz (加载hdl_graph_slam配置)"
echo ""
echo "🛑 停止系统:  ./stop_slam_system.sh"
echo "=========================================="
