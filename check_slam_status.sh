#!/bin/bash
# SLAM系统完整状态检查脚本 v2.0
# 增加hdl_graph_slam和地图生成检查

echo "=========================================="
echo "  SLAM系统完整状态检查 v2.0"
echo "=========================================="
date
echo ""

# 颜色定义
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

STATUS_OK=0
STATUS_WARNING=0
STATUS_ERROR=0

# ===== 1. 核心进程状态 =====
echo "===== 1. 核心进程状态 ====="

check_process() {
    PROCESS_NAME=$1
    DISPLAY_NAME=$2

    if pgrep -f "$PROCESS_NAME" > /dev/null; then
        PID=$(pgrep -f "$PROCESS_NAME" | head -1)
        CPU=$(ps aux | grep $PID | grep -v grep | awk '{print $3}')
        MEM=$(ps aux | grep $PID | grep -v grep | awk '{print $4}')
        echo -e "${GREEN}✅${NC} $DISPLAY_NAME (PID:$PID CPU:${CPU}% MEM:${MEM}%)"
        ((STATUS_OK++))
        return 0
    else
        echo -e "${RED}❌${NC} $DISPLAY_NAME 未运行"
        ((STATUS_ERROR++))
        return 1
    fi
}

check_process "ptp4l" "PTP 时间同步"
check_process "rosmaster" "ROS Master"
check_process "livox_ros_driver_node" "Livox Driver"
check_process "fastlio_mapping" "FAST-LIO"
check_process "hdl_graph_slam_nodelet" "hdl_graph_slam"

# ===== 2. ROS Nodelets 状态 =====
echo ""
echo "===== 2. hdl_graph_slam Nodelets ====="

if pgrep -f rosmaster > /dev/null; then
    EXPECTED_NODELETS=(
        "prefiltering_nodelet"
        "scan_matching_odometry_nodelet"
        "floor_detection_nodelet"
        "hdl_graph_slam_nodelet"
    )

    for nodelet in "${EXPECTED_NODELETS[@]}"; do
        if rosnode list 2>/dev/null | grep -q "$nodelet"; then
            echo -e "${GREEN}✅${NC} /$nodelet"
            ((STATUS_OK++))
        else
            echo -e "${RED}❌${NC} /$nodelet"
            ((STATUS_ERROR++))
        fi
    done
else
    echo -e "${YELLOW}⚠️${NC} ROS Master 未运行，无法检查"
    ((STATUS_WARNING++))
fi

# ===== 3. Topics 发布状态 =====
echo ""
echo "===== 3. 关键 Topics 状态 ====="

check_topic() {
    TOPIC_NAME=$1
    if rostopic list 2>/dev/null | grep -q "$TOPIC_NAME"; then
        # 检查是否真的在发布数据
        HZ=$(timeout 3 rostopic hz "$TOPIC_NAME" 2>&1 | grep "average rate" | awk '{print $3}')
        if [ -n "$HZ" ]; then
            echo -e "${GREEN}✅${NC} $TOPIC_NAME (${HZ} Hz)"
            ((STATUS_OK++))
        else
            echo -e "${YELLOW}⚠️${NC} $TOPIC_NAME (topic存在但无数据)"
            ((STATUS_WARNING++))
        fi
    else
        echo -e "${RED}❌${NC} $TOPIC_NAME (未找到)"
        ((STATUS_ERROR++))
    fi
}

if pgrep -f rosmaster > /dev/null; then
    check_topic "/cloud_registered"
    check_topic "/Odometry"
    check_topic "/odom_hdl"
    check_topic "/hdl_graph_slam/map_points"
else
    echo -e "${YELLOW}⚠️${NC} ROS Master 未运行"
fi

# ===== 4. 数据采集统计 =====
echo ""
echo "===== 4. 数据采集统计 ====="

SCAN_COUNT=$(ls ~/catkin_ws/src/FAST_LIO/PCD/scans_*.pcd 2>/dev/null | wc -l)
if [ $SCAN_COUNT -gt 0 ]; then
    LATEST_SCAN=$(ls -t ~/catkin_ws/src/FAST_LIO/PCD/scans_*.pcd | head -1)
    LATEST_TIME=$(stat -c %y "$LATEST_SCAN" | cut -d'.' -f1)
    TOTAL_SIZE=$(du -sh ~/catkin_ws/src/FAST_LIO/PCD/ 2>/dev/null | awk '{print $1}')

    echo -e "${GREEN}✅${NC} FAST-LIO点云采集: $SCAN_COUNT 个"
    echo "   最新扫描: $(basename $LATEST_SCAN)"
    echo "   更新时间: $LATEST_TIME"
    echo "   总大小: $TOTAL_SIZE"
    ((STATUS_OK++))
else
    echo -e "${YELLOW}⚠️${NC} 未找到FAST-LIO点云文件"
    ((STATUS_WARNING++))
fi

# ===== 5. 日志文件检查 =====
echo ""
echo "===== 5. 日志文件状态 ====="

check_log() {
    LOG_FILE=$1
    LOG_NAME=$2

    if [ -f "$LOG_FILE" ]; then
        LOG_SIZE=$(du -h "$LOG_FILE" | awk '{print $1}')
        LOG_LINES=$(wc -l < "$LOG_FILE")
        LAST_MOD=$(stat -c %y "$LOG_FILE" | cut -d'.' -f1)

        echo -e "${GREEN}✅${NC} $LOG_NAME: $LOG_SIZE ($LOG_LINES 行)"
        echo "   最后更新: $LAST_MOD"

        # 检查是否有ERROR
        ERROR_COUNT=$(grep -c "ERROR\|Error\|error" "$LOG_FILE" 2>/dev/null || echo "0")
        if [ $ERROR_COUNT -gt 0 ]; then
            echo -e "   ${YELLOW}⚠️  发现 $ERROR_COUNT 个错误${NC}"
            ((STATUS_WARNING++))
        fi
    else
        echo -e "${RED}❌${NC} $LOG_NAME: 未找到"
        ((STATUS_ERROR++))
    fi
}

check_log "/tmp/fast_lio.log" "FAST-LIO"
check_log "/tmp/hdl_graph_slam.log" "hdl_graph_slam"
check_log "/tmp/livox_driver.log" "Livox Driver"

# ===== 6. 系统资源占用 =====
echo ""
echo "===== 6. 系统资源总览 ====="

TOTAL_CPU=0
TOTAL_MEM=0

for proc in "ptp4l" "rosmaster" "livox_ros_driver_node" "fastlio_mapping" "hdl_graph_slam"; do
    if pgrep -f "$proc" > /dev/null; then
        PROC_CPU=$(ps aux | grep -E "$proc" | grep -v grep | awk '{sum+=$3} END {print sum}')
        PROC_MEM=$(ps aux | grep -E "$proc" | grep -v grep | awk '{sum+=$4} END {print sum}')

        TOTAL_CPU=$(echo "$TOTAL_CPU + $PROC_CPU" | bc)
        TOTAL_MEM=$(echo "$TOTAL_MEM + $PROC_MEM" | bc)
    fi
done

echo "总CPU占用: ${TOTAL_CPU}%"
echo "总内存占用: ${TOTAL_MEM}%"

# 检查系统负载
LOAD_AVG=$(uptime | awk -F'load average:' '{print $2}' | awk '{print $1}' | tr -d ',')
echo "系统负载 (1分钟): $LOAD_AVG"

# ===== 7. 网络连接状态 =====
echo ""
echo "===== 7. 网络连接状态 ====="

# 检查Livox Avia连接
if ping -c 1 -W 1 192.168.2.108 > /dev/null 2>&1; then
    echo -e "${GREEN}✅${NC} Livox Avia (192.168.2.108) 可达"
    ((STATUS_OK++))
else
    echo -e "${RED}❌${NC} Livox Avia (192.168.2.108) 不可达"
    ((STATUS_ERROR++))
fi

# 检查直连网口 enp89s0
if ip link show enp89s0 > /dev/null 2>&1; then
    IP_ADDR=$(ip addr show enp89s0 | grep "inet " | awk '{print $2}')
    echo -e "${GREEN}✅${NC} 直连网口 enp89s0 存在 ($IP_ADDR)"
    ((STATUS_OK++))
else
    echo -e "${RED}❌${NC} 直连网口 enp89s0 未配置"
    ((STATUS_ERROR++))
fi

# ===== 8. 总结 =====
echo ""
echo "=========================================="
echo "状态总结:"
echo -e "  ${GREEN}✅ 正常: $STATUS_OK${NC}"
echo -e "  ${YELLOW}⚠️  警告: $STATUS_WARNING${NC}"
echo -e "  ${RED}❌ 错误: $STATUS_ERROR${NC}"
echo "=========================================="

if [ $STATUS_ERROR -eq 0 ] && [ $STATUS_WARNING -eq 0 ]; then
    echo -e "${GREEN}🎉 系统运行完全正常！${NC}"
    exit 0
elif [ $STATUS_ERROR -eq 0 ]; then
    echo -e "${YELLOW}⚠️  系统基本正常，但有警告项${NC}"
    exit 1
else
    echo -e "${RED}❌ 系统存在错误，请检查${NC}"
    exit 2
fi
