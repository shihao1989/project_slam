#!/usr/bin/env python3
"""
Simple PCD Map Publisher for RViz Visualization
发布保存的PCD地图到RViz进行可视化
"""

import rospy
import sensor_msgs.point_cloud2 as pc2
from sensor_msgs.msg import PointCloud2, PointField
from std_msgs.msg import Header
import struct
import sys

def read_pcd(filename):
    """Read ASCII PCD file and return points"""
    points = []
    data_started = False

    with open(filename, 'r') as f:
        for line in f:
            if data_started:
                parts = line.strip().split()
                if len(parts) >= 4:
                    x, y, z, intensity = map(float, parts[:4])
                    points.append([x, y, z, intensity])
            elif line.startswith('DATA'):
                data_started = True

    return points

def create_pointcloud2(points, frame_id='map', timestamp=None):
    """Convert points list to PointCloud2 message"""
    if timestamp is None:
        timestamp = rospy.Time.now()

    header = Header()
    header.stamp = timestamp
    header.frame_id = frame_id

    fields = [
        PointField('x', 0, PointField.FLOAT32, 1),
        PointField('y', 4, PointField.FLOAT32, 1),
        PointField('z', 8, PointField.FLOAT32, 1),
        PointField('intensity', 12, PointField.FLOAT32, 1),
    ]

    # Pack points into binary data
    cloud_data = []
    for p in points:
        cloud_data.append(struct.pack('ffff', p[0], p[1], p[2], p[3]))

    cloud_msg = PointCloud2()
    cloud_msg.header = header
    cloud_msg.height = 1
    cloud_msg.width = len(points)
    cloud_msg.fields = fields
    cloud_msg.is_bigendian = False
    cloud_msg.point_step = 16
    cloud_msg.row_step = cloud_msg.point_step * cloud_msg.width
    cloud_msg.is_dense = True
    cloud_msg.data = b''.join(cloud_data)

    return cloud_msg

def main():
    if len(sys.argv) < 2:
        print("Usage: ./publish_pcd_map.py <path_to_pcd_file>")
        print("Example: ./publish_pcd_map.py /home/jgc/maps/fast_lio_sam_20251024_162040/sequence/sequence_map.pcd")
        sys.exit(1)

    pcd_file = sys.argv[1]

    rospy.init_node('pcd_map_publisher', anonymous=True)
    pub = rospy.Publisher('/pcd_map', PointCloud2, queue_size=1, latch=True)

    print(f"📂 读取PCD文件: {pcd_file}")
    points = read_pcd(pcd_file)
    print(f"✅ 加载了 {len(points)} 个点")

    print("📡 发布点云到 /pcd_map 话题...")
    cloud_msg = create_pointcloud2(points, frame_id='map')

    # Wait for subscriber
    rospy.sleep(1)

    # Publish continuously
    rate = rospy.Rate(1)  # 1 Hz
    print("✅ 点云已发布！在RViz中添加PointCloud2显示，订阅 /pcd_map 话题")
    print("   Fixed Frame: map")
    print("   Topic: /pcd_map")
    print("\n按 Ctrl+C 停止...")

    while not rospy.is_shutdown():
        pub.publish(cloud_msg)
        rate.sleep()

if __name__ == '__main__':
    try:
        main()
    except rospy.ROSInterruptException:
        pass
