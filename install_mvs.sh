#!/bin/bash

###############################################################################
# MVS 2.1.2 安装脚本
# 自动安装海康MVS SDK并配置环境
###############################################################################

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${BLUE}║          海康MVS 2.1.2 SDK 安装                         ║${NC}"
echo -e "${BLUE}╚══════════════════════════════════════════════════════════╝${NC}"
echo ""

# 检查deb包是否存在
DEB_FILE="/home/jgc/project_slam/MVS-2.1.2_x86_64_20231116.deb"

if [ ! -f "${DEB_FILE}" ]; then
    echo -e "${RED}❌ 找不到安装包: ${DEB_FILE}${NC}"
    exit 1
fi

echo -e "${GREEN}✓ 找到安装包: ${DEB_FILE} (77MB)${NC}"
echo ""

# 步骤1: 安装系统依赖
echo -e "${BLUE}===== 步骤1: 安装系统依赖 =====${NC}"
sudo apt-get update
sudo apt-get install -y \
    libusb-1.0-0-dev \
    libgstreamer1.0-dev \
    libgstreamer-plugins-base1.0-dev \
    libxml2-dev \
    build-essential \
    cmake \
    git

echo -e "${GREEN}✓ 系统依赖安装完成${NC}"
echo ""

# 步骤2: 安装MVS SDK
echo -e "${BLUE}===== 步骤2: 安装MVS SDK =====${NC}"
sudo dpkg -i "${DEB_FILE}"

# 修复可能的依赖问题
echo -e "${YELLOW}修复依赖关系...${NC}"
sudo apt-get install -f -y

echo -e "${GREEN}✓ MVS SDK 安装完成${NC}"
echo ""

# 步骤3: 配置环境变量
echo -e "${BLUE}===== 步骤3: 配置环境变量 =====${NC}"

if ! grep -q "LD_LIBRARY_PATH=/opt/MVS/lib" ~/.bashrc; then
    echo "" >> ~/.bashrc
    echo "# Hikvision MVS SDK" >> ~/.bashrc
    echo 'export LD_LIBRARY_PATH=/opt/MVS/lib:$LD_LIBRARY_PATH' >> ~/.bashrc
    echo -e "${GREEN}✓ 已添加环境变量到 ~/.bashrc${NC}"
else
    echo -e "${YELLOW}⚠️  环境变量已存在${NC}"
fi

# 立即生效
export LD_LIBRARY_PATH=/opt/MVS/lib:$LD_LIBRARY_PATH

echo ""

# 步骤4: 验证安装
echo -e "${BLUE}===== 步骤4: 验证安装 =====${NC}"

if [ ! -d "/opt/MVS" ]; then
    echo -e "${RED}❌ /opt/MVS 目录不存在${NC}"
    exit 1
fi

echo -e "${GREEN}✓ /opt/MVS 目录存在${NC}"

if [ ! -f "/opt/MVS/bin/MVS" ]; then
    echo -e "${RED}❌ MVS可执行文件不存在${NC}"
    exit 1
fi

echo -e "${GREEN}✓ MVS可执行文件存在${NC}"

# 检查库依赖
echo ""
echo -e "${BLUE}检查库依赖...${NC}"
MISSING=$(ldd /opt/MVS/bin/MVS | grep "not found" || true)

if [ -n "$MISSING" ]; then
    echo -e "${RED}❌ 缺少以下库:${NC}"
    echo "$MISSING"
    exit 1
else
    echo -e "${GREEN}✓ 所有依赖库都已找到${NC}"
fi

echo ""

# 显示安装信息
echo -e "${BLUE}===== 安装信息 =====${NC}"
ls -lh /opt/MVS/
echo ""

echo -e "${GREEN}╔══════════════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║            MVS 2.1.2 安装成功！                         ║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════════════════╝${NC}"
echo ""

echo -e "${YELLOW}下一步操作:${NC}"
echo ""
echo "1. 使环境变量生效:"
echo "   source ~/.bashrc"
echo ""
echo "2. 启动MVS GUI:"
echo "   /opt/MVS/bin/MVS"
echo ""
echo "3. 在MVS中配置相机:"
echo "   - IP地址: 192.168.3.101"
echo "   - 分辨率: 1224×1024"
echo "   - 帧率: 5 FPS"
echo ""
echo "详细配置步骤请参考: ~/project_slam/CAMERA_QUICK_START.md"
echo ""
