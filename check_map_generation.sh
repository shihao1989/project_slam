#!/bin/bash
# 地图生成状态检查脚本
# 实时监控hdl_graph_slam地图生成情况

echo "=========================================="
echo "  hdl_graph_slam 地图生成状态检查"
echo "=========================================="
echo ""

# 检查ROS Master
if ! pgrep -f rosmaster > /dev/null; then
    echo "❌ ROS Master 未运行"
    exit 1
fi

# 检查hdl_graph_slam是否运行
if ! pgrep -f hdl_graph_slam_nodelet > /dev/null; then
    echo "❌ hdl_graph_slam 未运行"
    echo "   请先启动系统: ./start_full_slam.sh"
    exit 1
fi

echo "✅ hdl_graph_slam 正在运行"
echo ""

# ===== 1. 检查Topics =====
echo "===== 1. Topics 状态 ====="

if rostopic list 2>/dev/null | grep -q "/hdl_graph_slam/map_points"; then
    echo "✅ /hdl_graph_slam/map_points"
else
    echo "❌ /hdl_graph_slam/map_points 未找到"
fi

if rostopic list 2>/dev/null | grep -q "/odom_hdl"; then
    echo "✅ /odom_hdl"
else
    echo "❌ /odom_hdl 未找到"
fi

if rostopic list 2>/dev/null | grep -q "/hdl_graph_slam/markers"; then
    echo "✅ /hdl_graph_slam/markers (可视化)"
else
    echo "⚠️  /hdl_graph_slam/markers 未找到"
fi

# ===== 2. 检查地图点云数据 =====
echo ""
echo "===== 2. 地图点云数据 ====="

# 尝试读取地图点云
timeout 5 rostopic echo /hdl_graph_slam/map_points -n 1 > /tmp/map_data_check.txt 2>&1 &
ECHO_PID=$!
sleep 5

if [ -s /tmp/map_data_check.txt ] && grep -q "header:" /tmp/map_data_check.txt; then
    echo "✅ 地图点云正在发布"

    # 提取地图信息
    if grep -q "width:" /tmp/map_data_check.txt; then
        WIDTH=$(grep "width:" /tmp/map_data_check.txt | head -1 | awk '{print $2}')
        echo "   地图点数: $WIDTH"
    fi

    if grep -q "frame_id:" /tmp/map_data_check.txt; then
        FRAME=$(grep "frame_id:" /tmp/map_data_check.txt | head -1 | awk '{print $2}' | tr -d '"')
        echo "   坐标系: $FRAME"
    fi

    if grep -q "stamp:" /tmp/map_data_check.txt; then
        STAMP=$(grep "secs:" /tmp/map_data_check.txt | head -1 | awk '{print $2}')
        echo "   时间戳: $STAMP"
    fi
else
    echo "⚠️  地图点云暂无数据"
    echo "   原因可能:"
    echo "   - 机器人静止未运动（需要移动触发关键帧）"
    echo "   - 关键帧数量不足（室内配置需移动>1m）"
    echo "   - 点云质量不足（检查雷达连接）"
fi

rm -f /tmp/map_data_check.txt

# ===== 3. 检查关键帧和回环 =====
echo ""
echo "===== 3. 关键帧统计 ====="

# 从日志中提取关键帧信息
if [ -f /tmp/hdl_graph_slam.log ]; then
    KEYFRAME_COUNT=$(grep -c "keyframe" /tmp/hdl_graph_slam.log 2>/dev/null || echo "0")
    LOOP_COUNT=$(grep -c "loop" /tmp/hdl_graph_slam.log 2>/dev/null || echo "0")

    echo "📊 关键帧生成: $KEYFRAME_COUNT 次"
    echo "🔄 回环检测: $LOOP_COUNT 次"

    # 显示最近的关键帧日志
    if [ $KEYFRAME_COUNT -gt 0 ]; then
        echo ""
        echo "最近的关键帧日志:"
        grep "keyframe" /tmp/hdl_graph_slam.log | tail -3 | sed 's/^/   /'
    fi
else
    echo "⚠️  未找到hdl_graph_slam日志文件"
fi

# ===== 4. 检查FAST-LIO点云采集 =====
echo ""
echo "===== 4. FAST-LIO 点云采集 ====="

SCAN_COUNT=$(ls ~/catkin_ws/src/FAST_LIO/PCD/scans_*.pcd 2>/dev/null | wc -l)
if [ $SCAN_COUNT -gt 0 ]; then
    LATEST_SCAN=$(ls -t ~/catkin_ws/src/FAST_LIO/PCD/scans_*.pcd 2>/dev/null | head -1)
    SCAN_SIZE=$(du -h "$LATEST_SCAN" 2>/dev/null | awk '{print $1}')

    echo "✅ 已采集点云扫描: $SCAN_COUNT 个"
    echo "   最新扫描: $(basename $LATEST_SCAN)"
    echo "   文件大小: $SCAN_SIZE"
else
    echo "⚠️  未找到点云文件"
fi

# ===== 5. 实时发布频率 =====
echo ""
echo "===== 5. Topic 发布频率 ====="

echo "正在测量 /cloud_registered 频率..."
FAST_LIO_HZ=$(timeout 5 rostopic hz /cloud_registered 2>&1 | grep "average rate" | awk '{print $3}' || echo "N/A")
echo "  FAST-LIO点云: ${FAST_LIO_HZ} Hz"

echo "正在测量 /odom_hdl 频率..."
HDL_ODOM_HZ=$(timeout 5 rostopic hz /odom_hdl 2>&1 | grep "average rate" | awk '{print $3}' || echo "N/A")
echo "  hdl_graph_slam里程计: ${HDL_ODOM_HZ} Hz"

# ===== 6. 系统资源占用 =====
echo ""
echo "===== 6. 系统资源占用 ====="

if pgrep -f fastlio_mapping > /dev/null; then
    FASTLIO_CPU=$(ps aux | grep fastlio_mapping | grep -v grep | awk '{print $3}')
    FASTLIO_MEM=$(ps aux | grep fastlio_mapping | grep -v grep | awk '{print $4}')
    echo "FAST-LIO:         CPU: ${FASTLIO_CPU}%  MEM: ${FASTLIO_MEM}%"
fi

if pgrep -f hdl_graph_slam_nodelet > /dev/null; then
    HDL_CPU=$(ps aux | grep hdl_graph_slam_nodelet | grep -v grep | awk '{print $3}' | head -1)
    HDL_MEM=$(ps aux | grep hdl_graph_slam_nodelet | grep -v grep | awk '{print $4}' | head -1)
    echo "hdl_graph_slam:   CPU: ${HDL_CPU}%  MEM: ${HDL_MEM}%"
fi

# ===== 总结 =====
echo ""
echo "=========================================="
echo "💡 提示:"
echo "  - 机器人静止时不会生成新的地图数据"
echo "  - 室内模式需移动 >1m 才触发关键帧"
echo "  - 室外模式需移动 >5m 才触发关键帧"
echo ""
echo "🔄 持续监控:"
echo "  watch -n 2 ./check_map_generation.sh"
echo ""
echo "📊 可视化地图:"
echo "  rviz"
echo "  然后添加 /hdl_graph_slam/map_points (PointCloud2)"
echo "=========================================="
