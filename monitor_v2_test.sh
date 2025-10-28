#!/bin/bash
# v2参数测试实时监控脚本
# 用途: 实时监控关键帧和回环检测情况

echo "=========================================="
echo "  v2参数优化 - 实时监控"
echo "=========================================="
echo ""
echo "修改的参数:"
echo "  keyframe_delta_trans: 0.25 → 0.35m"
echo "  distance_thresh: 8.0 → 12.0m"
echo "  fitness_score_thresh: 0.4 → 0.6"
echo ""
echo "目标:"
echo "  关键帧密度: 3.5-4.0/min (保持在目标范围)"
echo "  回环成功率: 30-50% (改善至可接受水平)"
echo ""
echo "=========================================="
echo ""

# 检查日志文件是否存在
if [ ! -f /tmp/hdl_graph_slam.log ]; then
    echo "❌ /tmp/hdl_graph_slam.log 不存在，系统可能未启动"
    exit 1
fi

# 统计关键帧
KEYFRAMES_RAW=$(grep "flush_keyframe_queue - keyframes len:" /tmp/hdl_graph_slam.log | tail -1 | awk '{print $NF}')
if [ -z "$KEYFRAMES_RAW" ]; then
    KEYFRAMES=0
else
    # Extract numeric value from "len:112" format
    KEYFRAMES=$(echo "$KEYFRAMES_RAW" | sed 's/len://g' | grep -oE '[0-9]+' || echo 0)
fi

# 统计FAST-LIO扫描数
SCANS=$(ls /home/jgc/catkin_ws/src/FAST_LIO/PCD/*.pcd 2>/dev/null | wc -l)

# 统计回环检测
LOOP_ATTEMPTS=$(grep -c "loop detection" /tmp/hdl_graph_slam.log 2>/dev/null || echo 0)
LOOP_NOT_FOUND=$(grep -c "loop not found" /tmp/hdl_graph_slam.log 2>/dev/null || echo 0)
LOOP_FOUND=$(grep -c "loop found" /tmp/hdl_graph_slam.log 2>/dev/null || echo 0)

# 获取Pose Graph信息
LAST_GRAPH=$(grep "nodes:" /tmp/hdl_graph_slam.log | tail -1)
if [ ! -z "$LAST_GRAPH" ]; then
    NODES=$(echo "$LAST_GRAPH" | awk '{print $2}')
    EDGES=$(echo "$LAST_GRAPH" | awk '{print $4}')
else
    NODES="N/A"
    EDGES="N/A"
fi

# 计算成功率
if [ "$LOOP_ATTEMPTS" -gt 0 ]; then
    LOOP_SUCCESS_RATE=$(echo "scale=2; $LOOP_FOUND * 100 / $LOOP_ATTEMPTS" | bc)
else
    LOOP_SUCCESS_RATE="N/A"
fi

# 计算关键帧接受率
if [ "$SCANS" -gt 0 ]; then
    KEYFRAME_ACCEPT_RATE=$(echo "scale=2; $KEYFRAMES * 100 / $SCANS" | bc)
else
    KEYFRAME_ACCEPT_RATE="N/A"
fi

# 输出统计结果
echo "📊 当前统计:"
echo ""
echo "  🔹 关键帧生成:"
echo "     总关键帧数: $KEYFRAMES"
echo "     FAST-LIO扫描: $SCANS"
echo "     接受率: ${KEYFRAME_ACCEPT_RATE}%"
echo ""
echo "  🔹 回环检测:"
echo "     尝试次数: $LOOP_ATTEMPTS"
echo "     成功次数: $LOOP_FOUND"
echo "     失败次数: $LOOP_NOT_FOUND"
echo "     成功率: ${LOOP_SUCCESS_RATE}%"
echo ""
echo "  🔹 Pose Graph:"
echo "     节点数: $NODES"
echo "     边数: $EDGES"
echo ""

# 对比v1结果
echo "=========================================="
echo "📈 与v1对比:"
echo "=========================================="
echo ""
echo "  v1 (keyframe_delta_trans=0.25):"
echo "     关键帧: 115个/24min (4.79/min)"
echo "     回环成功率: 2.78% (2/72)"
echo ""
echo "  v2 (keyframe_delta_trans=0.35) 当前:"
echo "     关键帧: $KEYFRAMES"
echo "     回环成功率: ${LOOP_SUCCESS_RATE}%"
echo ""

# 评估状态
echo "=========================================="
echo "🎯 评估:"
echo "=========================================="
echo ""

# 评估关键帧
if [ "$KEYFRAMES" -ge 80 ]; then
    echo "  ✅ 关键帧数量: 达标 ($KEYFRAMES ≥ 80)"
elif [ "$KEYFRAMES" -ge 60 ]; then
    echo "  ⚠️  关键帧数量: 接近目标 ($KEYFRAMES)"
else
    echo "  ❌ 关键帧数量: 不足 ($KEYFRAMES < 60)"
fi

# 评估回环成功率
if [ "$LOOP_SUCCESS_RATE" != "N/A" ]; then
    RATE_INT=$(echo "$LOOP_SUCCESS_RATE" | awk '{print int($1)}')
    if [ "$RATE_INT" -ge 85 ]; then
        echo "  ✅ 回环成功率: 达标 (${LOOP_SUCCESS_RATE}% ≥ 85%)"
    elif [ "$RATE_INT" -ge 30 ]; then
        echo "  ⚠️  回环成功率: 改善中 (${LOOP_SUCCESS_RATE}%)"
    elif [ "$RATE_INT" -ge 10 ]; then
        echo "  ⚠️  回环成功率: 略有改善 (${LOOP_SUCCESS_RATE}% vs v1的2.78%)"
    else
        echo "  ❌ 回环成功率: 仍然过低 (${LOOP_SUCCESS_RATE}%)"
    fi
else
    echo "  ⏳ 回环成功率: 尚无数据"
fi

echo ""
echo "=========================================="
echo "提示: 使用 watch -n 2 \"bash $(realpath $0)\" 实时监控"
echo "=========================================="
