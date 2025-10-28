#!/bin/bash

# FAST-LIO-SAM 保存地图可视化工具
# 自动启动 ROS + 发布地图 + RViz 查看

show_help() {
    echo "=========================================="
    echo "  FAST-LIO-SAM 地图可视化工具"
    echo "=========================================="
    echo ""
    echo "用法: $0 [地图路径]"
    echo ""
    echo "示例:"
    echo "  $0                                    # 查看最新地图"
    echo "  $0 /path/to/map                       # 查看指定地图"
    echo "  $0 latest                             # 查看最新地图"
    echo ""
    echo "操作提示:"
    echo "  - RViz中添加PointCloud2显示"
    echo "  - Topic: /pcd_map"
    echo "  - Fixed Frame: map"
    echo "  - 可调整点大小、颜色等"
    echo "=========================================="
}

get_latest_map() {
    ls -td /home/jgc/maps/fast_lio_sam_* 2>/dev/null | head -1
}

cleanup() {
    echo ""
    echo "🛑 停止可视化..."
    pkill -f "publish_pcd_map.py"
    pkill -f "rviz"
    pkill -f "roscore"
    sleep 1
    echo "✅ 已清理"
    exit 0
}

trap cleanup SIGINT SIGTERM

# 参数处理
MAP_PATH="$1"

if [ "$MAP_PATH" == "-h" ] || [ "$MAP_PATH" == "--help" ]; then
    show_help
    exit 0
fi

if [ -z "$MAP_PATH" ] || [ "$MAP_PATH" == "latest" ]; then
    MAP_PATH=$(get_latest_map)
    if [ -z "$MAP_PATH" ]; then
        echo "❌ 没有找到任何保存的地图"
        exit 1
    fi
    echo "📍 使用最新地图: $MAP_PATH"
fi

# 验证地图路径
if [ ! -d "$MAP_PATH" ]; then
    echo "❌ 地图路径不存在: $MAP_PATH"
    exit 1
fi

PCD_FILE="$MAP_PATH/sequence/sequence_map.pcd"

if [ ! -f "$PCD_FILE" ]; then
    echo "❌ 地图文件不存在: $PCD_FILE"
    exit 1
fi

echo "=========================================="
echo "  FAST-LIO-SAM 地图可视化"
echo "=========================================="
echo "地图路径: $MAP_PATH"
echo "PCD文件: $PCD_FILE"
echo ""

# 显示地图统计
NUM_SCANS=$(ls "$MAP_PATH"/sequence/scans/*.pcd 2>/dev/null | wc -l)
MAP_SIZE=$(du -sh "$MAP_PATH" | awk '{print $1}')
echo "关键帧数: $NUM_SCANS"
echo "地图大小: $MAP_SIZE"
echo ""

# 1. 启动 roscore（如果未运行）
if ! pgrep -x "rosmaster" > /dev/null; then
    echo "🚀 启动 ROS Master..."
    roscore > /tmp/roscore_viz.log 2>&1 &
    sleep 2
    echo "✅ ROS Master 已启动"
else
    echo "✅ ROS Master 已运行"
fi

# 2. Source ROS 环境
source /opt/ros/noetic/setup.bash
cd /home/jgc/project_slam

# 3. 启动地图发布器
echo "📡 启动地图发布器..."
chmod +x publish_pcd_map.py
./publish_pcd_map.py "$PCD_FILE" > /tmp/pcd_publisher.log 2>&1 &
PCD_PUB_PID=$!
sleep 3

# 检查发布器是否成功启动
if ! ps -p $PCD_PUB_PID > /dev/null; then
    echo "❌ 地图发布器启动失败，查看日志: /tmp/pcd_publisher.log"
    cat /tmp/pcd_publisher.log
    exit 1
fi

echo "✅ 地图发布器已启动 (PID: $PCD_PUB_PID)"

# 4. 启动 RViz
echo "🎨 启动 RViz..."
echo ""
echo "=========================================="
echo "  RViz 配置步骤:"
echo "=========================================="
echo "1. 在左下角 'Add' 按钮添加 PointCloud2"
echo "2. Topic 选择: /pcd_map"
echo "3. Fixed Frame 设置为: map"
echo "4. 调整显示:"
echo "   - Size (点大小): 0.01 - 0.05"
echo "   - Color Transformer: Intensity 或 AxisColor"
echo "   - Style: Points 或 Squares"
echo "=========================================="
echo ""

rviz > /tmp/rviz_viz.log 2>&1 &
RVIZ_PID=$!

echo "✅ RViz 已启动 (PID: $RVIZ_PID)"
echo ""
echo "📊 实时监控话题:"
echo "   rostopic hz /pcd_map"
echo ""
echo "按 Ctrl+C 停止所有进程..."
echo ""

# 等待用户中断
wait $RVIZ_PID

# RViz 关闭后自动清理
cleanup
