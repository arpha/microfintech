import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

  Widget _buildPointRuleItem(IconData icon, String title, String points, String desc) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Icon(icon, color: Colors.orange[800], size: 20.sp),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(title, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold)),
                    Text(points, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: Colors.green)),
                  ],
                ),
                Text(desc, style: TextStyle(fontSize: 12.sp, color: Colors.grey[600])),
              ],
            ),
          ),
        ],
      ),
    );
  }
