#!/bin/bash
# 海康MVS SDK依赖安装脚本
# 用法: sudo bash install_camera_dependencies.sh

set -e

echo "===== 安装海康MVS SDK依赖包 ====="
echo ""

# 更新软件包列表
echo "1. 更新软件包列表..."
apt-get update

# 安装必需依赖
echo "2. 安装依赖包..."
apt-get install -y \
    libusb-1.0-0-dev \
    libgstreamer1.0-dev \
    libgstreamer-plugins-base1.0-dev \
    libxml2-dev \
    build-essential \
    cmake \
    git

# 验证安装
echo ""
echo "===== 验证安装 ====="
echo "libusb-1.0-0-dev:"
dpkg -l | grep libusb-1.0-0-dev | awk '{print "  " $2, $3}'

echo "libgstreamer1.0-dev:"
dpkg -l | grep libgstreamer1.0-dev | awk '{print "  " $2, $3}'

echo "libgstreamer-plugins-base1.0-dev:"
dpkg -l | grep libgstreamer-plugins-base1.0-dev | awk '{print "  " $2, $3}'

echo "libxml2-dev:"
dpkg -l | grep libxml2-dev | awk '{print "  " $2, $3}'

echo ""
echo "===== ✅ 依赖安装完成 ====="
