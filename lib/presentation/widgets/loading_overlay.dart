import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class LoadingOverlay extends StatelessWidget {
  final bool isLoading;
  final Widget child;
  final String? message;

  const LoadingOverlay({
    Key? key,
    required this.isLoading,
    required this.child,
    this.message,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        if (isLoading)
          Container(
            color: Colors.black54,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                   CircularProgressIndicator(color: Colors.white),
                  if (message != null) ...[
                     SizedBox(height: 16.h),
                    Text(
                       message!,
                       style:  TextStyle(color: Colors.white, fontSize: 14.sp),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}
