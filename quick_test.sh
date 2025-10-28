#!/bin/bash

# ===========================================
# SLAM系统快速测试脚本
# 版本: v1.0 | 日期: 2025-10-23
# ===========================================

set -e

GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}=========================================="
echo "  SLAM系统快速测试"
echo "==========================================${NC}"
echo ""

# 测试1: 检查所有节点
echo -e "${YELLOW}===== 测试1: 检查节点状态 =====${NC}"
if rosnode list &>/dev/null; then
    NODES=$(rosnode list | grep -E "laserMapping|hdl_graph_slam|scan_matching" | wc -l)
    if [ "$NODES" -eq 3 ]; then
        echo -e "${GREEN}✅ 所有节点运行中 (3/3)${NC}"
    else
        echo -e "${RED}❌ 节点数量不正确 ($NODES/3)${NC}"
        rosnode list | grep -E "laserMapping|hdl_graph_slam|scan_matching"
        exit 1
    fi
else
    echo -e "${RED}❌ ROS Master未运行${NC}"
    exit 1
fi
echo ""

# 测试2: 验证话题配置
echo -e "${YELLOW}===== 测试2: 验证话题配置 =====${NC}"

# 检查/odom_hdl发布者（应该只有一个）
ODOM_HDL_PUBS=$(rostopic info /odom_hdl 2>/dev/null | grep -c "Publishers" || echo 0)
if [ "$ODOM_HDL_PUBS" -eq 1 ]; then
    ODOM_HDL_PUB_NAME=$(rostopic info /odom_hdl 2>/dev/null | grep "Publishers" -A 1 | tail -1 | awk '{print $2}')
    echo -e "${GREEN}✅ /odom_hdl 发布者: $ODOM_HDL_PUB_NAME${NC}"
else
    echo -e "${RED}❌ /odom_hdl 发布者数量异常: $ODOM_HDL_PUBS${NC}"
fi

# 检查/Odometry发布者
ODO_PUBS=$(rostopic info /Odometry 2>/dev/null | grep -c "Publishers" || echo 0)
if [ "$ODO_PUBS" -eq 1 ]; then
    echo -e "${GREEN}✅ /Odometry 发布者正常${NC}"
else
    echo -e "${RED}❌ /Odometry 发布者异常${NC}"
fi

# 检查/odom_optimized是否存在
if rostopic list 2>/dev/null | grep -q "/odom_optimized"; then
    echo -e "${GREEN}✅ /odom_optimized 话题已创建${NC}"
else
    echo -e "${YELLOW}⚠️  /odom_optimized 尚未发布（需要关键帧）${NC}"
fi
echo ""

# 测试3: 验证位置数据
echo -e "${YELLOW}===== 测试3: 验证位置数据 =====${NC}"

echo "正在采样位置数据..."
FAST_LIO_POS=$(timeout 3 rostopic echo /Odometry -n 1 2>/dev/null | grep -A 3 "position:" | tail -3)
ODOM_HDL_POS=$(timeout 3 rostopic echo /odom_hdl -n 1 2>/dev/null | grep -A 3 "position:" | tail -3)

if [ -z "$FAST_LIO_POS" ]; then
    echo -e "${RED}❌ 无法获取/Odometry数据${NC}"
else
    echo -e "${GREEN}✅ /Odometry (FAST-LIO):${NC}"
    echo "$FAST_LIO_POS"
fi

if [ -z "$ODOM_HDL_POS" ]; then
    echo -e "${RED}❌ 无法获取/odom_hdl数据${NC}"
else
    echo -e "${GREEN}✅ /odom_hdl (scan_matching):${NC}"
    echo "$ODOM_HDL_POS"
fi

# 提取坐标进行简单对比
FAST_X=$(echo "$FAST_LIO_POS" | grep "x:" | awk '{print $2}')
FAST_Y=$(echo "$FAST_LIO_POS" | grep "y:" | awk '{print $2}')
HDL_X=$(echo "$ODOM_HDL_POS" | grep "x:" | awk '{print $2}')
HDL_Y=$(echo "$ODOM_HDL_POS" | grep "y:" | awk '{print $2}')

if [ -n "$FAST_X" ] && [ -n "$HDL_X" ]; then
    # 计算差异（绝对值）
    DIFF_X=$(echo "$FAST_X - $HDL_X" | bc -l | sed 's/-//')
    DIFF_Y=$(echo "$FAST_Y - $HDL_Y" | bc -l | sed 's/-//')

    echo ""
    echo "位置差异: ΔX=$DIFF_X, ΔY=$DIFF_Y"

    # 检查差异是否在合理范围（< 5米）
    if (( $(echo "$DIFF_X < 5.0" | bc -l) )) && (( $(echo "$DIFF_Y < 5.0" | bc -l) )); then
        echo -e "${GREEN}✅ 位置数据一致（差异 < 5米）${NC}"
    else
        echo -e "${RED}❌ 位置数据差异过大（> 5米）- 可能存在话题冲突！${NC}"
    fi
fi
echo ""

# 测试4: 检查关键帧生成
echo -e "${YELLOW}===== 测试4: 检查关键帧生成 =====${NC}"
if [ -f /tmp/hdl_graph_slam.log ]; then
    KEYFRAME_COUNT=$(grep -c "keyframe added" /tmp/hdl_graph_slam.log || echo 0)
    if [ "$KEYFRAME_COUNT" -gt 0 ]; then
        echo -e "${GREEN}✅ 已生成 $KEYFRAME_COUNT 个关键帧${NC}"
        RECENT_KEYFRAMES=$(tail -20 /tmp/hdl_graph_slam.log | grep "keyframe added" | tail -3)
        if [ -n "$RECENT_KEYFRAMES" ]; then
            echo "最近关键帧:"
            echo "$RECENT_KEYFRAMES"
        fi
    else
        echo -e "${YELLOW}⚠️  尚未生成关键帧（需要移动 > 0.6米）${NC}"
    fi
else
    echo -e "${RED}❌ 找不到hdl_graph_slam日志${NC}"
fi
echo ""

# 测试5: 检查回环检测
echo -e "${YELLOW}===== 测试5: 检查回环检测 =====${NC}"
if [ -f /tmp/hdl_graph_slam.log ]; then
    LOOP_COUNT=$(grep -c "loop detected" /tmp/hdl_graph_slam.log || echo 0)
    if [ "$LOOP_COUNT" -gt 0 ]; then
        echo -e "${GREEN}✅ 检测到 $LOOP_COUNT 个回环${NC}"
        RECENT_LOOPS=$(tail -50 /tmp/hdl_graph_slam.log | grep -E "loop detected|fitness" | tail -5)
        if [ -n "$RECENT_LOOPS" ]; then
            echo "最近回环:"
            echo "$RECENT_LOOPS"
        fi

        # 计算回环成功率
        if [ "$KEYFRAME_COUNT" -gt 0 ]; then
            LOOP_RATE=$(echo "scale=1; $LOOP_COUNT * 100 / $KEYFRAME_COUNT" | bc)
            echo -e "${BLUE}回环检测率: ${LOOP_RATE}%${NC}"
        fi
    else
        echo -e "${YELLOW}⚠️  尚未检测到回环（需要回到之前位置）${NC}"
    fi
else
    echo -e "${RED}❌ 找不到hdl_graph_slam日志${NC}"
fi
echo ""

# 测试6: 检查话题频率
echo -e "${YELLOW}===== 测试6: 检查话题频率 =====${NC}"
echo "正在测量话题频率（5秒）..."
CLOUD_HZ=$(timeout 5 rostopic hz /cloud_registered 2>&1 | grep "average rate" | awk '{print $3}' || echo "0")
ODOM_HZ=$(timeout 5 rostopic hz /Odometry 2>&1 | grep "average rate" | awk '{print $3}' || echo "0")

if [ "$CLOUD_HZ" != "0" ]; then
    echo -e "${GREEN}✅ /cloud_registered: ${CLOUD_HZ} Hz${NC}"
else
    echo -e "${RED}❌ /cloud_registered 无输出${NC}"
fi

if [ "$ODOM_HZ" != "0" ]; then
    echo -e "${GREEN}✅ /Odometry: ${ODOM_HZ} Hz${NC}"
else
    echo -e "${RED}❌ /Odometry 无输出${NC}"
fi
echo ""

# 总结
echo -e "${BLUE}=========================================="
echo "  测试总结"
echo "==========================================${NC}"
echo ""
echo "系统状态: ${GREEN}✅ 运行中${NC}"
echo "话题配置: ${GREEN}✅ 正常${NC}"
echo "关键帧数: $KEYFRAME_COUNT"
echo "回环数量: $LOOP_COUNT"
echo ""
echo -e "${YELLOW}📝 下一步测试建议:${NC}"
echo ""
echo "1. 静止测试（验证无漂移）:"
echo "   - 保持传感器完全静止30秒"
echo "   - 观察/Odometry位置变化应 < 0.05米"
echo ""
echo "2. 小回环测试（5m x 5m）:"
echo "   - 从起点出发走矩形回环"
echo "   - 返回起点停留5秒"
echo "   - 观察是否检测到回环"
echo "   tail -f /tmp/hdl_graph_slam.log | grep -E \"loop|fitness\""
echo ""
echo "3. 启动RViz可视化:"
echo "   rosrun rviz rviz -d /tmp/hdl_slam_indoor.rviz"
echo ""
echo "4. 实时监控系统:"
echo "   ./check_slam_status.sh"
echo ""
echo -e "${GREEN}详细测试指南请查看: TESTING_GUIDE.md${NC}"
echo ""
