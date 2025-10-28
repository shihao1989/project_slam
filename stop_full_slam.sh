#!/bin/bash
# 完整SLAM系统停止脚本
# 安全关闭所有SLAM组件

echo "=========================================="
echo "  停止完整SLAM系统"
echo "=========================================="
echo ""

SAVE_MAP=${1:-"no"}  # 是否保存地图: yes/no
MAP_DIR=""  # 地图保存目录（全局变量）

# ===== 1. 停止 hdl_graph_slam =====
echo "===== 1. 停止 hdl_graph_slam ====="
if pgrep -f hdl_graph_slam > /dev/null; then
    # 如果需要保存地图
    if [ "$SAVE_MAP" = "yes" ]; then
        echo "📦 保存地图中..."
        TIMESTAMP=$(date +%Y%m%d_%H%M%S)
        MAP_DIR=~/data_sda/project_slam/maps/$TIMESTAMP

        # 创建地图保存目录
        mkdir -p $MAP_DIR

        # 调用hdl_graph_slam的保存服务（正确参数）
        echo "   保存目录: $MAP_DIR"
        rosservice call /hdl_graph_slam/save_map "utm: false
resolution: 0.1
destination: '$MAP_DIR'" 2>&1 | grep -q "success: True" && echo "  ✅ 地图保存成功" || echo "  ⚠️  保存地图失败（可能无地图数据）"
        sleep 3
    fi

    echo "正在停止 hdl_graph_slam 相关节点..."
    pkill -SIGTERM -f hdl_graph_slam
    pkill -SIGTERM -f prefiltering_nodelet
    pkill -SIGTERM -f scan_matching_odometry_nodelet
    pkill -SIGTERM -f floor_detection_nodelet
    sleep 3

    # 强制停止（如果还在运行）
    if pgrep -f hdl_graph_slam > /dev/null; then
        echo "  强制停止..."
        pkill -SIGKILL -f hdl_graph_slam
    fi

    echo "✅ hdl_graph_slam 已停止"
else
    echo "⚠️  hdl_graph_slam 未在运行"
fi

# ===== 2. 停止 FAST-LIO =====
echo ""
echo "===== 2. 停止 FAST-LIO ====="
if pgrep -f fastlio_mapping > /dev/null; then
    echo "正在停止 FAST-LIO..."

    # 统计已采集的点云数
    SCAN_COUNT=$(ls ~/catkin_ws/src/FAST_LIO/PCD/scans_*.pcd 2>/dev/null | wc -l)
    if [ $SCAN_COUNT -gt 0 ]; then
        echo "  已采集点云: $SCAN_COUNT 个"
    fi

    pkill -SIGTERM -f fastlio_mapping
    sleep 2

    # 强制停止（如果还在运行）
    if pgrep -f fastlio_mapping > /dev/null; then
        echo "  强制停止..."
        pkill -SIGKILL -f fastlio_mapping
    fi

    echo "✅ FAST-LIO 已停止"
else
    echo "⚠️  FAST-LIO 未在运行"
fi

# ===== 3. 停止 Livox Driver =====
echo ""
echo "===== 3. 停止 Livox Driver ====="
if pgrep -f livox_ros_driver_node > /dev/null; then
    echo "正在停止 Livox Driver..."
    pkill -SIGTERM -f livox_ros_driver_node
    sleep 2

    if pgrep -f livox_ros_driver_node > /dev/null; then
        pkill -SIGKILL -f livox_ros_driver_node
    fi

    echo "✅ Livox Driver 已停止"
else
    echo "⚠️  Livox Driver 未在运行"
fi

# ===== 4. 停止 ROS Master =====
echo ""
echo "===== 4. 停止 ROS Master ====="
if pgrep -f rosmaster > /dev/null; then
    echo "正在停止 ROS Master..."
    pkill -SIGTERM -f rosmaster
    pkill -SIGTERM -f roscore
    sleep 2

    if pgrep -f rosmaster > /dev/null; then
        pkill -SIGKILL -f rosmaster
        pkill -SIGKILL -f roscore
    fi

    echo "✅ ROS Master 已停止"
else
    echo "⚠️  ROS Master 未在运行"
fi

# ===== 5. 停止 PTP =====
echo ""
echo "===== 5. 停止 PTP 主时钟 ====="
if pgrep -f "ptp4l" > /dev/null; then
    echo "正在停止 PTP..."
    echo "1qaz2wsx" | sudo -S pkill -SIGTERM ptp4l
    sleep 1

    if pgrep -f ptp4l > /dev/null; then
        echo "1qaz2wsx" | sudo -S pkill -SIGKILL ptp4l
    fi

    echo "✅ PTP 已停止"
else
    echo "⚠️  PTP 未在运行"
fi

# ===== 6. 清理残留进程 =====
echo ""
echo "===== 6. 清理残留进程 ====="
CLEANUP_KEYWORDS=("nodelet" "rosout" "roslaunch")
for keyword in "${CLEANUP_KEYWORDS[@]}"; do
    if pgrep -f "$keyword" > /dev/null; then
        pkill -SIGTERM -f "$keyword" 2>/dev/null
    fi
done
sleep 1

# 最终检查
REMAINING=$(ps aux | grep -E "ptp4l|rosmaster|livox|fastlio|hdl" | grep -v grep | grep -v stop_slam | wc -l)
if [ $REMAINING -gt 0 ]; then
    echo "⚠️  仍有 $REMAINING 个相关进程在运行"
    echo "   运行 ps aux | grep -E 'slam|ros' 查看详情"
else
    echo "✅ 所有进程已清理"
fi

# ===== 7. 日志归档（可选） =====
if [ "$SAVE_MAP" = "yes" ]; then
    echo ""
    echo "===== 7. 日志归档 ====="
    TIMESTAMP=$(date +%Y%m%d_%H%M%S)
    LOG_ARCHIVE_DIR=~/data_sda/project_slam/logs/$TIMESTAMP

    if [ -d /tmp ] && [ -f /tmp/fast_lio.log ]; then
        mkdir -p $LOG_ARCHIVE_DIR
        cp /tmp/ptp4l.log $LOG_ARCHIVE_DIR/ 2>/dev/null
        cp /tmp/roscore.log $LOG_ARCHIVE_DIR/ 2>/dev/null
        cp /tmp/livox_driver.log $LOG_ARCHIVE_DIR/ 2>/dev/null
        cp /tmp/fast_lio.log $LOG_ARCHIVE_DIR/ 2>/dev/null
        cp /tmp/hdl_graph_slam.log $LOG_ARCHIVE_DIR/ 2>/dev/null

        echo "✅ 日志已归档到: $LOG_ARCHIVE_DIR"
    fi
fi

# ===== 完成 =====
echo ""
echo "=========================================="
echo "✅ SLAM系统已完全停止"
echo "=========================================="
echo ""

if [ $SCAN_COUNT -gt 0 ]; then
    echo "📊 本次采集统计:"
    echo "  - 点云扫描: $SCAN_COUNT 个"
    echo "  - 存储位置: ~/catkin_ws/src/FAST_LIO/PCD/"
fi

echo ""
echo "📁 日志文件仍保留在 /tmp/ 目录:"
echo "  - /tmp/fast_lio.log"
echo "  - /tmp/hdl_graph_slam.log"
echo "  - /tmp/livox_driver.log"
echo ""

if [ "$SAVE_MAP" = "yes" ]; then
    echo "💾 地图保存位置:"
    if [ -n "$MAP_DIR" ] && [ -d "$MAP_DIR" ]; then
        echo "  📂 $MAP_DIR"
        # 列出保存的文件
        MAP_FILES=$(ls -lh "$MAP_DIR" 2>/dev/null | grep -v "^d" | wc -l)
        if [ $MAP_FILES -gt 0 ]; then
            echo "  ✅ 保存了 $MAP_FILES 个文件"
        else
            echo "  ⚠️  目录为空（可能无地图数据）"
        fi
    else
        echo "  ⚠️  地图未保存或保存失败"
    fi
    echo ""
fi

echo "🔄 重新启动系统:"
echo "  ./start_full_slam.sh [indoor|outdoor]"
echo "=========================================="
