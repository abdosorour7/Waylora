import 'package:flutter/material.dart';

class Interest {
  const Interest(this.id, this.icon);

  final String id;
  final IconData icon;

  String get labelKey => 'interest_$id';

  static const all = <Interest>[
    Interest('History', Icons.account_balance_outlined),
    Interest('Food', Icons.restaurant_outlined),
    Interest('Nature', Icons.park_outlined),
    Interest('Photography', Icons.photo_camera_outlined),
    Interest('Museums', Icons.museum_outlined),
    Interest('Religious Sites', Icons.mosque_outlined),
    Interest('Adventure', Icons.hiking_outlined),
    Interest('Shopping', Icons.shopping_bag_outlined),
  ];
}
