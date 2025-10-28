#!/bin/bash
# 说明: FAST-LIO-SAM 系统完整停止脚本
# 作者: Claude Code AI Assistant
# 版本: v2.0
# 日期: 2025-10-24

echo "=========================================="
echo "  FAST-LIO-SAM 系统停止脚本"
echo "=========================================="
echo ""

# 参数：是否保存地图
SAVE_MAP=${1:-"no"}

if [ "$SAVE_MAP" == "yes" ]; then
    echo "===== 1. 触发地图保存 ====="

    # 创建保存目录
    TIMESTAMP=$(date +%Y%m%d_%H%M%S)
    SAVE_DIR="/home/jgc/maps/fast_lio_sam_${TIMESTAMP}"
    mkdir -p "$SAVE_DIR"

    echo "保存地图到: $SAVE_DIR"

    # 发送保存指令
    rostopic pub /save_dir std_msgs/String "data: '$SAVE_DIR'" --once

    echo "等待保存完成（30秒）..."
    sleep 30

    # 检查保存结果
    if [ -d "$SAVE_DIR" ] && [ "$(ls -A $SAVE_DIR)" ]; then
        echo "✅ 地图保存成功:"
        ls -lh "$SAVE_DIR"
    else
        echo "⚠️  警告: 地图可能未正确保存"
    fi
    echo ""
fi

echo "===== $([ "$SAVE_MAP" == "yes" ] && echo "2" || echo "1"). 停止 FAST-LIO-SAM ====="
if pgrep -f "fast_lio_sam_node" > /dev/null; then
    pkill -SIGINT -f "fast_lio_sam_node"
    sleep 2
    if pgrep -f "fast_lio_sam_node" > /dev/null; then
        pkill -9 -f "fast_lio_sam_node"
    fi
    echo "✅ FAST-LIO-SAM 已停止"
else
    echo "⚠️  FAST-LIO-SAM 未运行"
fi

echo ""
echo "===== $([ "$SAVE_MAP" == "yes" ] && echo "3" || echo "2"). 停止 FAST-LIO (fastlio_mapping) ====="
if pgrep -f "fastlio_mapping" > /dev/null; then
    pkill -SIGINT -f "fastlio_mapping"
    sleep 2
    if pgrep -f "fastlio_mapping" > /dev/null; then
        pkill -9 -f "fastlio_mapping"
    fi
    echo "✅ FAST-LIO 已停止"
else
    echo "⚠️  FAST-LIO 未运行"
fi

echo ""
echo "===== $([ "$SAVE_MAP" == "yes" ] && echo "4" || echo "3"). 停止 Livox Driver ====="
if pgrep -f "livox_lidar_msg" > /dev/null; then
    pkill -SIGINT -f "livox_lidar_msg"
    sleep 2
    if pgrep -f "livox_lidar_msg" > /dev/null; then
        pkill -9 -f "livox_lidar_msg"
    fi
    echo "✅ Livox Driver 已停止"
else
    echo "⚠️  Livox Driver 未运行"
fi

echo ""
echo "===== $([ "$SAVE_MAP" == "yes" ] && echo "5" || echo "4"). 停止 ROS Master ====="
if pgrep -f "rosmaster" > /dev/null; then
    pkill -SIGINT -f "roscore"
    pkill -SIGINT -f "rosmaster"
    sleep 2
    if pgrep -f "rosmaster" > /dev/null; then
        pkill -9 -f "roscore"
        pkill -9 -f "rosmaster"
    fi
    echo "✅ ROS Master 已停止"
else
    echo "⚠️  ROS Master 未运行"
fi

echo ""
echo "===== $([ "$SAVE_MAP" == "yes" ] && echo "6" || echo "5"). 停止 PTP 主时钟 ====="
if pgrep -f "ptp4l" > /dev/null; then
    echo "1qaz2wsx" | sudo -S pkill -SIGINT ptp4l
    sleep 1
    if pgrep -f "ptp4l" > /dev/null; then
        echo "1qaz2wsx" | sudo -S pkill -9 ptp4l
    fi
    echo "✅ PTP 主时钟已停止"
else
    echo "⚠️  PTP 主时钟未运行"
fi

echo ""
echo "===== $([ "$SAVE_MAP" == "yes" ] && echo "7" || echo "6"). 清理残留进程 ====="
# 清理可能的ROS节点残留
pkill -f "rviz" 2>/dev/null || true
sleep 1

echo ""
echo "===== $([ "$SAVE_MAP" == "yes" ] && echo "8" || echo "7"). 验证停止状态 ====="
REMAINING=$(ps aux | grep -E "ptp4l|rosmaster|livox|fastlio|fast_lio_sam|rviz" | grep -v grep | wc -l)

if [ $REMAINING -eq 0 ]; then
    echo "✅ 所有进程已完全停止"
else
    echo "⚠️  发现残留进程 ($REMAINING 个):"
    ps aux | grep -E "ptp4l|rosmaster|livox|fastlio|fast_lio_sam|rviz" | grep -v grep | awk '{printf "  %-35s PID: %s\n", $11, $2}'
    echo ""
    echo "如需强制清理，运行: killall -9 rosmaster roscore"
fi

echo ""
echo "===== ✅ 系统停止完成 ====="
echo ""
echo "📁 日志文件已保留:"
echo "  - /tmp/ptp4l.log"
echo "  - /tmp/roscore.log"
echo "  - /tmp/livox_driver.log"
echo "  - /tmp/fast_lio_sam.log"
echo ""

if [ "$SAVE_MAP" == "yes" ]; then
    echo "💾 地图保存位置: $SAVE_DIR"
    if [ -f "$SAVE_DIR/poses_kitti.txt" ]; then
        POSE_COUNT=$(wc -l < "$SAVE_DIR/poses_kitti.txt")
        echo "    关键帧数量: $POSE_COUNT"
    fi
    if [ -f "$SAVE_DIR"/*_map.pcd ]; then
        MAP_SIZE=$(du -h "$SAVE_DIR"/*_map.pcd | cut -f1)
        echo "    地图大小: $MAP_SIZE"
    fi
    echo ""
fi

echo "🔄 重新启动系统: ./start_fast_lio_sam.sh"
echo "=========================================="
