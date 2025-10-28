#!/bin/bash
# 标准化配置监控脚本
# 监控关键指标: transform错误、回环检测、关键帧数量

echo "=========================================="
echo "  标准化配置监控 - 实时指标"
echo "=========================================="
echo ""
echo "📊 监控时间: $(date '+%Y-%m-%d %H:%M:%S')"
echo ""

# 1. 检查transform错误
echo "===== 1. Transform错误统计 ====="
TRANSFORM_ERRORS=$(grep "too large transform" /tmp/hdl_graph_slam.log 2>/dev/null | wc -l)
RECENT_ERRORS=$(tail -200 /tmp/hdl_graph_slam.log 2>/dev/null | grep "too large transform" | wc -l)

echo "总错误数: $TRANSFORM_ERRORS"
echo "最近200行错误: $RECENT_ERRORS"

if [ $RECENT_ERRORS -gt 0 ]; then
    echo ""
    echo "最新错误示例:"
    tail -200 /tmp/hdl_graph_slam.log | grep "too large transform" | tail -3 | while read line; do
        echo "  $line"
    done
fi

# 2. 检查回环检测
echo ""
echo "===== 2. 回环检测统计 ====="
LOOP_TOTAL=$(grep "loop found!!" /tmp/hdl_graph_slam.log 2>/dev/null | wc -l)
LOOP_FAILED=$(grep "loop not found" /tmp/hdl_graph_slam.log 2>/dev/null | wc -l)

echo "成功回环: $LOOP_TOTAL"
echo "失败回环: $LOOP_FAILED"

if [ $LOOP_TOTAL -gt 0 ]; then
    SUCCESS_RATE=$(awk "BEGIN {printf \"%.1f\", $LOOP_TOTAL/($LOOP_TOTAL+$LOOP_FAILED)*100}")
    echo "成功率: ${SUCCESS_RATE}%"
fi

# 最新回环信息
LATEST_LOOP=$(grep "loop found!!" /tmp/hdl_graph_slam.log 2>/dev/null | tail -1)
if [ -n "$LATEST_LOOP" ]; then
    echo ""
    echo "最新回环:"
    echo "  $LATEST_LOOP"
fi

# 3. 检查关键帧数量
echo ""
echo "===== 3. 关键帧统计 ====="
# 从markers话题获取关键帧数
timeout 3 rostopic echo /hdl_graph_slam/markers --noarr -n 1 2>/dev/null > /tmp/marker_check.txt
if grep -q "points:" /tmp/marker_check.txt 2>/dev/null; then
    KEYFRAME_COUNT=$(grep -A 1 "points:" /tmp/marker_check.txt | grep -o "length: [0-9]*" | awk '{print $2}')
    if [ -n "$KEYFRAME_COUNT" ]; then
        echo "当前关键帧数: $KEYFRAME_COUNT"
    else
        echo "⚠️ 无法解析关键帧数量"
    fi
else
    echo "⚠️ markers话题暂无数据（等待运动触发）"
fi
rm -f /tmp/marker_check.txt

# 4. 检查优化性能
echo ""
echo "===== 4. 图优化性能 ====="
OPTIMIZE_COUNT=$(grep "optimize graph" /tmp/hdl_graph_slam.log 2>/dev/null | wc -l)
echo "优化次数: $OPTIMIZE_COUNT"

# 最近一次优化时间
LATEST_OPT=$(grep "optimize graph" /tmp/hdl_graph_slam.log 2>/dev/null | tail -1 | grep -o "[0-9]*\.[0-9]* msec" || echo "N/A")
if [ "$LATEST_OPT" != "N/A" ]; then
    echo "最新优化耗时: $LATEST_OPT"
fi

# 5. 参数验证
echo ""
echo "===== 5. 配置参数验证 ====="
# 检查是否使用了标准配置文件
if ps aux | grep "hdl_fastlio_outdoor_standard.launch" | grep -v grep > /dev/null; then
    echo "✅ 使用标准化室外配置"
elif ps aux | grep "hdl_fastlio_indoor_standard.launch" | grep -v grep > /dev/null; then
    echo "✅ 使用标准化室内配置"
else
    echo "⚠️ 未使用标准配置文件"
fi

# 从日志验证关键参数
echo ""
echo "关键参数加载情况:"
if grep -q "downsample: VOXELGRID 0.3" /tmp/hdl_graph_slam.log; then
    echo "  ✅ 降采样: VOXELGRID 0.3"
fi
if grep -q "outlier_removal: STATISTICAL" /tmp/hdl_graph_slam.log; then
    echo "  ✅ 离群点移除: STATISTICAL"
fi
if grep -q "registration: FAST_GICP" /tmp/hdl_graph_slam.log; then
    echo "  ✅ 配准方法: FAST_GICP"
fi

# 6. TF状态
echo ""
echo "===== 6. TF树状态 ====="
TF_PUBLISHERS=$(rostopic info /tf 2>/dev/null | grep -A 10 "Publishers:" | grep "^ \* /" | wc -l)
echo "TF发布者数量: $TF_PUBLISHERS"
if [ $TF_PUBLISHERS -eq 1 ]; then
    echo "  ✅ 无TF冲突"
    PUBLISHER_NAME=$(rostopic info /tf 2>/dev/null | grep "^ \* /" | awk '{print $2}')
    echo "  发布者: $PUBLISHER_NAME"
else
    echo "  ⚠️ 检测到多个TF发布者"
    rostopic info /tf 2>/dev/null | grep "^ \* /"
fi

# 7. 性能评估
echo ""
echo "=========================================="
echo "  性能评估总结"
echo "=========================================="

# Transform错误评级
if [ $RECENT_ERRORS -eq 0 ]; then
    echo "✅ Transform稳定性: 优秀 (无错误)"
elif [ $RECENT_ERRORS -lt 5 ]; then
    echo "✅ Transform稳定性: 良好 (错误<5)"
elif [ $RECENT_ERRORS -lt 20 ]; then
    echo "⚠️  Transform稳定性: 一般 (错误<20)"
else
    echo "❌ Transform稳定性: 差 (错误≥20)"
fi

# 回环检测评级
if [ $LOOP_TOTAL -gt 0 ]; then
    if [ $SUCCESS_RATE == "100.0" ]; then
        echo "✅ 回环检测: 优秀 (100%成功率)"
    elif awk "BEGIN {exit !($SUCCESS_RATE >= 80)}"; then
        echo "✅ 回环检测: 良好 (≥80%成功率)"
    else
        echo "⚠️  回环检测: 需改进 (<80%成功率)"
    fi
else
    echo "⏳ 回环检测: 等待触发"
fi

# 关键帧评级
if [ -n "$KEYFRAME_COUNT" ]; then
    if [ $KEYFRAME_COUNT -gt 10 ]; then
        echo "✅ 地图构建: 正常 (${KEYFRAME_COUNT}个关键帧)"
    else
        echo "⏳ 地图构建: 初始化中 (${KEYFRAME_COUNT}个关键帧)"
    fi
else
    echo "⏳ 地图构建: 等待运动"
fi

echo ""
echo "=========================================="
echo "📁 详细日志: /tmp/hdl_graph_slam.log"
echo "🔄 持续监控: watch -n 5 ./monitor_standard_config.sh"
echo "=========================================="
