#!/bin/bash

###############################################################################
# LiDAR-Camera标定数据采集脚本
# 用途: 采集Livox Avia + 海康相机的同步数据用于外参标定
# 作者: AI Assistant
# 日期: 2025-10-27
###############################################################################

set -e  # 遇到错误立即退出

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 配置参数
CAMERA_ID=${1:-1}  # 相机编号 (默认1)
SCENE_ID=${2:-0}   # 场景编号 (默认0)
DATA_DIR="/home/jgc/project_slam/calibration_data/camera_${CAMERA_ID}"
BAG_DIR="${DATA_DIR}/bags"
IMAGE_DIR="${DATA_DIR}/images"
PCD_DIR="${DATA_DIR}/pcds"
LOG_DIR="${DATA_DIR}/logs"

# 创建目录
echo -e "${BLUE}===== 创建数据目录 =====${NC}"
mkdir -p "${BAG_DIR}"
mkdir -p "${IMAGE_DIR}"
mkdir -p "${PCD_DIR}"
mkdir -p "${LOG_DIR}"

echo -e "${GREEN}✅ 数据目录已创建:${NC}"
echo "  - BAG: ${BAG_DIR}"
echo "  - IMAGE: ${IMAGE_DIR}"
echo "  - PCD: ${PCD_DIR}"
echo ""

# 检查ROS是否运行
if ! pgrep -x "rosmaster" > /dev/null; then
    echo -e "${RED}❌ ROS Master未运行!${NC}"
    echo "请先启动: roscore"
    exit 1
fi

# 检查LiDAR话题
echo -e "${BLUE}===== 检查LiDAR话题 =====${NC}"
if ! rostopic list | grep -q "/livox/lidar"; then
    echo -e "${YELLOW}⚠️  LiDAR话题未发布${NC}"
    echo "请启动Livox驱动: roslaunch livox_ros_driver livox_lidar_msg.launch"
    echo ""
    read -p "是否继续? (y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
else
    echo -e "${GREEN}✅ LiDAR话题正常${NC}"
    rostopic hz /livox/lidar --window 10 &
    HZ_PID=$!
    sleep 3
    kill $HZ_PID 2>/dev/null || true
fi

# 检查相机话题
echo -e "${BLUE}===== 检查相机话题 =====${NC}"
CAMERA_TOPIC="/camera_${CAMERA_ID}/image_raw"
if ! rostopic list | grep -q "${CAMERA_TOPIC}"; then
    echo -e "${YELLOW}⚠️  相机话题未发布: ${CAMERA_TOPIC}${NC}"
    echo "请启动相机驱动: roslaunch hikrobot_camera camera_${CAMERA_ID}.launch"
    echo ""
    read -p "是否继续? (y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        exit 1
    fi
else
    echo -e "${GREEN}✅ 相机话题正常${NC}"
    rostopic hz ${CAMERA_TOPIC} --window 10 &
    HZ_PID=$!
    sleep 3
    kill $HZ_PID 2>/dev/null || true
fi

# 显示采集指南
echo ""
echo -e "${BLUE}╔═══════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║         LiDAR-Camera 标定数据采集指南                    ║${NC}"
echo -e "${BLUE}╚═══════════════════════════════════════════════════════════╝${NC}"
echo ""
echo -e "${YELLOW}场景选择要求:${NC}"
echo "  1. 包含明显的直线边缘 (建筑物、地面线、集装箱等)"
echo "  2. 边缘在LiDAR和相机视野中都可见"
echo "  3. 避免动态物体 (车辆、人员)"
echo "  4. 不同场景应有不同的距离和角度"
echo ""
echo -e "${YELLOW}建议采集的5个场景:${NC}"
echo "  - 场景0: 近距离 (5-10米), 包含竖直边缘"
echo "  - 场景1: 中距离 (10-20米), 包含水平边缘"
echo "  - 场景2: 远距离 (20-30米), 包含倾斜边缘"
echo "  - 场景3: 近距离 (5-10米), 不同角度"
echo "  - 场景4: 中距离 (10-20米), 复杂边缘"
echo ""
echo -e "${YELLOW}当前场景:${NC} 场景${SCENE_ID}"
echo ""

# 等待用户确认
read -p "请将传感器对准场景, 按Enter开始录制..." -r
echo ""

# 开始录制
BAG_FILE="${BAG_DIR}/scene_${SCENE_ID}.bag"
DURATION=10  # 录制10秒

echo -e "${GREEN}===== 开始录制数据 (${DURATION}秒) =====${NC}"
echo "录制话题:"
echo "  - /livox/lidar"
echo "  - ${CAMERA_TOPIC}"
echo "  - /camera_${CAMERA_ID}/camera_info"
echo ""

rosbag record \
    -O "${BAG_FILE}" \
    --duration=${DURATION} \
    /livox/lidar \
    ${CAMERA_TOPIC} \
    /camera_${CAMERA_ID}/camera_info \
    2>&1 | tee "${LOG_DIR}/record_scene_${SCENE_ID}.log"

# 检查rosbag文件
if [ ! -f "${BAG_FILE}" ]; then
    echo -e "${RED}❌ Rosbag录制失败!${NC}"
    exit 1
fi

BAG_SIZE=$(du -h "${BAG_FILE}" | cut -f1)
echo -e "${GREEN}✅ 录制完成: ${BAG_FILE} (${BAG_SIZE})${NC}"
echo ""

# 显示rosbag信息
echo -e "${BLUE}===== Rosbag信息 =====${NC}"
rosbag info "${BAG_FILE}" | head -20
echo ""

# 提取图像帧 (从rosbag中间位置提取一帧)
echo -e "${BLUE}===== 提取图像帧 =====${NC}"
IMAGE_FILE="${IMAGE_DIR}/${SCENE_ID}.png"

# 使用rostopic echo提取一帧图像
timeout 30s rosrun image_view extract_images \
    _sec_per_frame:=100 \
    image:=${CAMERA_TOPIC} \
    _filename_format:="${IMAGE_DIR}/${SCENE_ID}_%04i.png" &

EXTRACT_PID=$!

# 播放rosbag (跳到中间位置)
sleep 2
rosbag play "${BAG_FILE}" --start=5 --duration=1 > /dev/null 2>&1 || true

# 等待提取完成
sleep 3
kill $EXTRACT_PID 2>/dev/null || true

# 重命名提取的图像
if ls ${IMAGE_DIR}/${SCENE_ID}_*.png 1> /dev/null 2>&1; then
    mv ${IMAGE_DIR}/${SCENE_ID}_*.png "${IMAGE_FILE}"
    echo -e "${GREEN}✅ 图像已保存: ${IMAGE_FILE}${NC}"
else
    echo -e "${YELLOW}⚠️  图像提取失败, 请手动提取${NC}"
fi

# 转换PCD文件
echo ""
echo -e "${BLUE}===== 转换PCD文件 =====${NC}"
PCD_FILE="${PCD_DIR}/${SCENE_ID}.pcd"

# 创建临时launch文件
TEMP_LAUNCH="/tmp/bag_to_pcd_${SCENE_ID}.launch"
cat > "${TEMP_LAUNCH}" << EOF
<launch>
    <node pkg="livox_camera_calib" type="bag_to_pcd" name="bag_to_pcd" output="screen">
        <param name="bag_file" value="${BAG_FILE}" />
        <param name="pcd_file" value="${PCD_FILE}" />
        <param name="lidar_topic" value="/livox/lidar" />
    </node>
</launch>
EOF

# 运行转换
timeout 60s roslaunch "${TEMP_LAUNCH}" || true
rm -f "${TEMP_LAUNCH}"

if [ -f "${PCD_FILE}" ]; then
    PCD_SIZE=$(du -h "${PCD_FILE}" | cut -f1)
    echo -e "${GREEN}✅ PCD已保存: ${PCD_FILE} (${PCD_SIZE})${NC}"
else
    echo -e "${YELLOW}⚠️  PCD转换失败${NC}"
    echo "请手动转换: rosrun pcl_ros bag_to_pcd ${BAG_FILE} /livox/lidar ${PCD_DIR}"
fi

# 数据验证
echo ""
echo -e "${BLUE}===== 数据采集总结 =====${NC}"
echo "场景${SCENE_ID}:"
echo "  ✓ Rosbag: ${BAG_FILE} (${BAG_SIZE})"
[ -f "${IMAGE_FILE}" ] && echo "  ✓ Image: ${IMAGE_FILE}" || echo "  ✗ Image: 缺失"
[ -f "${PCD_FILE}" ] && echo "  ✓ PCD: ${PCD_FILE} (${PCD_SIZE})" || echo "  ✗ PCD: 缺失"
echo ""

# 提示下一步
NEXT_SCENE=$((SCENE_ID + 1))
if [ ${NEXT_SCENE} -lt 5 ]; then
    echo -e "${YELLOW}下一步: 采集场景${NEXT_SCENE}${NC}"
    echo "运行: bash $0 ${CAMERA_ID} ${NEXT_SCENE}"
else
    echo -e "${GREEN}✅ 全部5个场景已采集完成!${NC}"
    echo ""
    echo -e "${BLUE}下一步: 运行标定${NC}"
    echo "1. 检查相机内参:"
    echo "   rostopic echo /camera_${CAMERA_ID}/camera_info -n 1"
    echo ""
    echo "2. 更新配置文件中的相机内参:"
    echo "   vi /home/jgc/project_slam/config/camera_${CAMERA_ID}_calib.yaml"
    echo ""
    echo "3. 运行标定:"
    echo "   roslaunch livox_camera_calib multi_calib.launch config_file:=/home/jgc/project_slam/config/camera_${CAMERA_ID}_calib.yaml"
fi

echo ""
echo -e "${GREEN}===== 数据采集脚本结束 =====${NC}"
