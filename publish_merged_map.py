#!/usr/bin/env python3
"""
持续发布合并后的PCD地图到ROS topic
"""
import rospy
import struct
from sensor_msgs.msg import PointCloud2, PointField
import std_msgs.msg

def read_pcd_file(filename):
    """读取PCD文件并返回点云数据"""
    print(f"正在读取 {filename}...")

    with open(filename, 'rb') as f:
        # 读取头部
        header_lines = []
        while True:
            line = f.readline().decode('ascii', errors='ignore').strip()
            header_lines.append(line)
            if line.startswith('DATA'):
                break

        # 读取二进制数据
        binary_data = f.read()

    # 解析头部信息
    points_count = 0
    for line in header_lines:
        if line.startswith('POINTS'):
            points_count = int(line.split()[1])
            break

    print(f"✓ 读取完成: {points_count:,} 个点, {len(binary_data)/1024/1024:.1f} MB")
    return binary_data, points_count

def create_pointcloud2_msg(binary_data, points_count, frame_id="camera_init"):
    """创建PointCloud2消息"""
    msg = PointCloud2()
    msg.header = std_msgs.msg.Header()
    msg.header.stamp = rospy.Time.now()
    msg.header.frame_id = frame_id

    # 定义点云字段 (x, y, z, intensity, normal_x, normal_y, normal_z, curvature)
    msg.fields = [
        PointField('x', 0, PointField.FLOAT32, 1),
        PointField('y', 4, PointField.FLOAT32, 1),
        PointField('z', 8, PointField.FLOAT32, 1),
        PointField('intensity', 12, PointField.FLOAT32, 1),
        PointField('normal_x', 16, PointField.FLOAT32, 1),
        PointField('normal_y', 20, PointField.FLOAT32, 1),
        PointField('normal_z', 24, PointField.FLOAT32, 1),
        PointField('curvature', 28, PointField.FLOAT32, 1),
    ]

    msg.is_bigendian = False
    msg.point_step = 32  # 8 fields * 4 bytes
    msg.row_step = msg.point_step * points_count
    msg.is_dense = True
    msg.height = 1
    msg.width = points_count
    msg.data = binary_data

    return msg

def main():
    import sys
    rospy.init_node('merged_map_publisher', anonymous=False)

    # 支持命令行参数
    default_pcd = '/home/jgc/project_slam/merged_downsampled_10x.pcd'
    if len(sys.argv) > 1:
        default_pcd = sys.argv[1]

    pcd_file = rospy.get_param('~pcd_file', default_pcd)
    frame_id = rospy.get_param('~frame_id', 'camera_init')
    rate_hz = rospy.get_param('~rate', 1.0)  # 发布频率

    pub = rospy.Publisher('/merged_map', PointCloud2, queue_size=1, latch=True)

    print("=" * 60)
    print("合并地图发布器")
    print("=" * 60)
    print(f"PCD文件: {pcd_file}")
    print(f"Frame ID: {frame_id}")
    print(f"发布频率: {rate_hz} Hz")
    print(f"Topic: /merged_map")
    print("=" * 60)

    # 读取PCD文件
    try:
        binary_data, points_count = read_pcd_file(pcd_file)
    except Exception as e:
        rospy.logerr(f"无法读取PCD文件: {e}")
        return

    # 创建消息
    cloud_msg = create_pointcloud2_msg(binary_data, points_count, frame_id)

    print(f"\n开始发布点云...")
    print(f"按 Ctrl+C 停止\n")

    rate = rospy.Rate(rate_hz)
    count = 0

    while not rospy.is_shutdown():
        cloud_msg.header.stamp = rospy.Time.now()
        pub.publish(cloud_msg)

        count += 1
        if count % 10 == 0:
            print(f"已发布 {count} 次, 订阅者: {pub.get_num_connections()}")

        rate.sleep()

if __name__ == '__main__':
    try:
        main()
    except rospy.ROSInterruptException:
        pass
    except KeyboardInterrupt:
        print("\n发布器已停止")
