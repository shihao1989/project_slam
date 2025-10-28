#!/bin/bash
# 配置相机网络（VLAN 301）
# 用法: sudo bash setup_camera_network.sh

set -e

echo "===== 配置相机网络 (VLAN 301) ====="
echo ""

# 检测物理网络接口
echo "1. 检测当前网络接口..."
PHYSICAL_IFACE=$(ip route | grep "192.168.2.0/24" | awk '{print $3}' | head -1)

if [ -z "$PHYSICAL_IFACE" ]; then
    echo "⚠️  未检测到Livox网络接口 (192.168.2.0/24)"
    echo "请手动指定物理接口名称:"
    read -p "物理接口名称 (如 enp89s0): " PHYSICAL_IFACE
fi

echo "✅ 使用物理接口: $PHYSICAL_IFACE"
echo ""

# 加载8021q模块（VLAN支持）
echo "2. 加载VLAN模块..."
modprobe 8021q
lsmod | grep 8021q || echo "⚠️  8021q模块加载失败"

# 创建VLAN 301接口
echo "3. 创建VLAN 301接口..."
if ip link show ${PHYSICAL_IFACE}.301 > /dev/null 2>&1; then
    echo "  VLAN 301接口已存在，删除重建..."
    ip link set dev ${PHYSICAL_IFACE}.301 down
    ip link delete ${PHYSICAL_IFACE}.301
fi

ip link add link $PHYSICAL_IFACE name ${PHYSICAL_IFACE}.301 type vlan id 301
echo "✅ VLAN 301接口创建成功"

# 配置IP地址
echo "4. 配置IP地址..."
ip addr add 192.168.3.1/24 dev ${PHYSICAL_IFACE}.301
ip link set dev ${PHYSICAL_IFACE}.301 up
echo "✅ IP配置完成: 192.168.3.1/24"

# 验证接口
echo ""
echo "5. 验证接口状态..."
ip addr show ${PHYSICAL_IFACE}.301

# 测试连通性（需要相机已连接）
echo ""
echo "6. 测试相机连通性..."
for i in {101..114}; do
    IP="192.168.3.$i"
    echo -n "  Camera $(($i-100)) ($IP): "
    if ping -c 1 -W 1 $IP > /dev/null 2>&1; then
        echo "✅ Online"
    else
        echo "⚠️  Offline (相机可能未连接或未配置)"
    fi
done

echo ""
echo "===== ✅ 网络配置完成 ====="
echo ""
echo "提示："
echo "  - 相机网段: 192.168.3.0/24"
echo "  - 服务器IP: 192.168.3.1"
echo "  - 相机IP范围: 192.168.3.101 ~ 192.168.3.114"
echo ""
echo "持久化配置（可选）："
echo "  sudo cp config/99-camera-vlan.yaml /etc/netplan/"
echo "  sudo netplan apply"
