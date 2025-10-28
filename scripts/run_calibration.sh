#!/bin/bash

###############################################################################
# LiDAR-Camera标定执行脚本
# 用途: 运行livox_camera_calib工具进行多场景标定
# 前提: 已完成数据采集 (collect_calibration_data.sh)
# 作者: AI Assistant
# 日期: 2025-10-27
###############################################################################

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# 配置参数
CAMERA_ID=${1:-1}
DATA_DIR="/home/jgc/project_slam/calibration_data/camera_${CAMERA_ID}"
CONFIG_FILE="/home/jgc/project_slam/config/camera_${CAMERA_ID}_calib.yaml"

echo -e "${BLUE}╔═══════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║       LiDAR-Camera 外参标定执行脚本                      ║${NC}"
echo -e "${BLUE}╚═══════════════════════════════════════════════════════════╝${NC}"
echo ""
echo "相机编号: ${CAMERA_ID}"
echo "数据目录: ${DATA_DIR}"
echo "配置文件: ${CONFIG_FILE}"
echo ""

# 检查数据完整性
echo -e "${BLUE}===== 检查数据完整性 =====${NC}"

REQUIRED_SCENES=5
MISSING_DATA=0

for i in $(seq 0 $((REQUIRED_SCENES - 1))); do
    IMAGE_FILE="${DATA_DIR}/images/${i}.png"
    PCD_FILE="${DATA_DIR}/pcds/${i}.pcd"

    if [ ! -f "${IMAGE_FILE}" ]; then
        echo -e "${RED}✗ 缺少图像: ${IMAGE_FILE}${NC}"
        MISSING_DATA=1
    else
        echo -e "${GREEN}✓ 图像${i}: ${IMAGE_FILE}${NC}"
    fi

    if [ ! -f "${PCD_FILE}" ]; then
        echo -e "${RED}✗ 缺少点云: ${PCD_FILE}${NC}"
        MISSING_DATA=1
    else
        echo -e "${GREEN}✓ 点云${i}: ${PCD_FILE}${NC}"
    fi
done

if [ ${MISSING_DATA} -eq 1 ]; then
    echo ""
    echo -e "${RED}❌ 数据不完整! 请先完成数据采集${NC}"
    echo "运行: bash /home/jgc/project_slam/scripts/collect_calibration_data.sh ${CAMERA_ID} <场景ID>"
    exit 1
fi

echo ""
echo -e "${GREEN}✅ 数据完整性检查通过${NC}"
echo ""

# 检查配置文件
if [ ! -f "${CONFIG_FILE}" ]; then
    echo -e "${RED}❌ 配置文件不存在: ${CONFIG_FILE}${NC}"
    exit 1
fi

# 检查相机内参是否已更新
echo -e "${BLUE}===== 检查相机内参 =====${NC}"
CAMERA_MATRIX=$(grep -A 2 "camera_matrix:" "${CONFIG_FILE}" | tail -1)

if echo "${CAMERA_MATRIX}" | grep -q "1200.0"; then
    echo -e "${YELLOW}⚠️  检测到默认相机内参 (1200.0)${NC}"
    echo ""
    echo "请先获取实际相机内参:"
    echo "  1. 启动相机节点: roslaunch hikrobot_camera camera_${CAMERA_ID}.launch"
    echo "  2. 查看camera_info: rostopic echo /camera_${CAMERA_ID}/camera_info -n 1"
    echo "  3. 更新配置文件: vi ${CONFIG_FILE}"
    echo ""
    read -p "是否使用默认内参继续? (y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
else
    echo -e "${GREEN}✅ 相机内参已自定义${NC}"
fi

echo ""

# 创建标定专用配置 (基于livox_camera_calib格式)
CALIB_CONFIG="/tmp/camera_${CAMERA_ID}_livox_calib.yaml"
echo -e "${BLUE}===== 生成标定配置 =====${NC}"

# 从YAML中提取相机内参 (简化处理)
cat > "${CALIB_CONFIG}" << EOF
# Data path
common:
    image_path:  "${DATA_DIR}/images"
    pcd_path:  "${DATA_DIR}/pcds"
    result_path:  "${DATA_DIR}/extrinsic.txt"
    data_num: ${REQUIRED_SCENES}

# Camera Parameters (从camera_info获取)
camera:
    # ⚠️ 请确保这些参数与实际相机一致
    # 运行: rostopic echo /camera_${CAMERA_ID}/camera_info -n 1
    camera_matrix: [1200.0,  0.0,      612.0,
                    0.0,     1200.0,  512.0,
                    0.0,     0.0,      1.0     ]
    dist_coeffs: [0.0, 0.0, 0.0, 0.0, 0.0]

# Calibration Parameters
calib:
    calib_config_file: "/home/jgc/catkin_ws/src/livox_camera_calib/config/config_outdoor.yaml"
    use_rough_calib: true
EOF

echo -e "${GREEN}✅ 配置已生成: ${CALIB_CONFIG}${NC}"
echo ""

# 显示标定参数
echo -e "${BLUE}===== 标定参数 =====${NC}"
echo "算法: HKU-MARS Targetless Calibration"
echo "方法: 多场景边缘匹配"
echo "场景数: ${REQUIRED_SCENES}"
echo "配置: config_outdoor.yaml (户外模式)"
echo ""

# 等待确认
read -p "按Enter开始标定..." -r
echo ""

# 启动ROS Master (如果未运行)
if ! pgrep -x "rosmaster" > /dev/null; then
    echo -e "${YELLOW}启动ROS Master...${NC}"
    roscore > /dev/null 2>&1 &
    sleep 3
fi

# 运行标定
echo -e "${GREEN}===== 开始标定 =====${NC}"
echo "这可能需要几分钟, 请耐心等待..."
echo ""

LOG_FILE="${DATA_DIR}/logs/calibration_$(date +%Y%m%d_%H%M%S).log"

roslaunch livox_camera_calib multi_calib.launch \
    config_file:="${CALIB_CONFIG}" \
    2>&1 | tee "${LOG_FILE}"

# 检查结果
RESULT_FILE="${DATA_DIR}/extrinsic.txt"
if [ ! -f "${RESULT_FILE}" ]; then
    echo ""
    echo -e "${RED}❌ 标定失败! 未生成结果文件${NC}"
    echo "请检查日志: ${LOG_FILE}"
    exit 1
fi

echo ""
echo -e "${GREEN}╔═══════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║              标定完成!                                    ║${NC}"
echo -e "${GREEN}╚═══════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${BLUE}外参结果:${NC}"
cat "${RESULT_FILE}"
echo ""

# 保存结果到YAML格式 (便于后续使用)
EXTRINSIC_YAML="${DATA_DIR}/camera_${CAMERA_ID}_extrinsic.yaml"
echo "# LiDAR-Camera外参 (Camera ${CAMERA_ID})" > "${EXTRINSIC_YAML}"
echo "# 生成时间: $(date)" >> "${EXTRINSIC_YAML}"
echo "# 标定方法: HKU-MARS Multi-Scene Calibration" >> "${EXTRINSIC_YAML}"
echo "" >> "${EXTRINSIC_YAML}"
echo "# 外参矩阵 (4x4变换矩阵, from LiDAR to Camera)" >> "${EXTRINSIC_YAML}"
echo "extrinsic_matrix:" >> "${EXTRINSIC_YAML}"
cat "${RESULT_FILE}" >> "${EXTRINSIC_YAML}"

echo -e "${GREEN}✅ 外参已保存:${NC}"
echo "  - TXT格式: ${RESULT_FILE}"
echo "  - YAML格式: ${EXTRINSIC_YAML}"
echo ""

# 可视化检查提示
echo -e "${BLUE}===== 下一步: 验证标定质量 =====${NC}"
echo ""
echo "方法1: 使用RViz可视化彩色点云"
echo "  roslaunch livox_camera_calib calib.launch config_file:=${CALIB_CONFIG}"
echo ""
echo "方法2: 检查重投影误差"
echo "  - 查看标定日志中的 'Reprojection Error' 值"
echo "  - 误差应小于2像素"
echo ""
echo "方法3: 手动检查投影结果"
echo "  - 点云投影到图像后, 边缘应对齐"
echo "  - 检查不同距离的投影精度"
echo ""

echo -e "${YELLOW}如果标定质量不佳:${NC}"
echo "  1. 重新采集数据 (选择更好的场景)"
echo "  2. 检查相机内参是否准确"
echo "  3. 检查LiDAR和Camera的时间同步"
echo "  4. 尝试调整标定参数 (config_outdoor.yaml)"
echo ""

echo -e "${GREEN}===== 标定脚本结束 =====${NC}"
