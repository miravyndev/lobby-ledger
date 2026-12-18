// Icon keys stored in the database mapped to Material icons, plus the round
// tinted badge used for accounts and categories.

import 'package:flutter/material.dart';

const Map<String, IconData> kCategoryIcons = <String, IconData>{
  'food': Icons.restaurant_rounded,
  'coffee': Icons.local_cafe_rounded,
  'transport': Icons.directions_car_rounded,
  'taxi': Icons.local_taxi_rounded,
  'shopping': Icons.shopping_bag_rounded,
  'bills': Icons.receipt_long_rounded,
  'health': Icons.favorite_rounded,
  'home': Icons.home_rounded,
  'education': Icons.school_rounded,
  'fun': Icons.sports_esports_rounded,
  'gift': Icons.card_giftcard_rounded,
  'salary': Icons.work_rounded,
  'work': Icons.laptop_mac_rounded,
  'invest': Icons.trending_up_rounded,
  'money': Icons.payments_rounded,
  'family': Icons.family_restroom_rounded,
  'pets': Icons.pets_rounded,
  'travel': Icons.flight_takeoff_rounded,
  'phone': Icons.phone_android_rounded,
  'clothes': Icons.checkroom_rounded,
  'other': Icons.category_rounded,
};

const Map<String, IconData> kAccountIcons = <String, IconData>{
  'cash': Icons.payments_rounded,
  'bank': Icons.account_balance_rounded,
  'wallet': Icons.account_balance_wallet_rounded,
  'card': Icons.credit_card_rounded,
  'savings': Icons.savings_rounded,
  'business': Icons.storefront_rounded,
};

IconData categoryIcon(String key) => kCategoryIcons[key] ?? Icons.category_rounded;

IconData accountIcon(String key) => kAccountIcons[key] ?? Icons.account_balance_wallet_rounded;

class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    required this.color,
    this.size = 44,
    this.radius = 14,
    this.iconSize,
  });

  final IconData icon;
  final Color color;
  final double size;
  final double radius;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[color.withAlpha(58), color.withAlpha(16)],
        ),
        border: Border.all(color: color.withAlpha(80), width: 1),
      ),
      child: Icon(icon, color: color, size: iconSize ?? size * 0.5),
    );
  }
}
