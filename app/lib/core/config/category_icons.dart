import 'package:flutter/material.dart';

/// Representation of a selectable category icon with domain-specific metadata.
class CategoryIconItem {
  final String name;
  final IconData icon;
  final String label;
  final String keywords;

  const CategoryIconItem({
    required this.name,
    required this.icon,
    required this.label,
    required this.keywords,
  });
}

/// Catalog of category icons tailored specifically for the
/// Home Appliances, Consumer Durables & Field Credit Sales business.
class CategoryIcons {
  CategoryIcons._();

  static const List<CategoryIconItem> availableIcons = [
    // 1. Kitchen & Cooking Appliances
    CategoryIconItem(
      name: 'blender',
      icon: Icons.blender_outlined,
      label: 'Mixer / Grinder',
      keywords: 'mixer grinder blender juicer wet grinder kitchen appliance',
    ),
    CategoryIconItem(
      name: 'gas-stove',
      icon: Icons.local_fire_department_outlined,
      label: 'Gas Stove / Cooktop',
      keywords: 'gas stove burner cooktop induction flame cooking',
    ),
    CategoryIconItem(
      name: 'frying-pan',
      icon: Icons.soup_kitchen_outlined,
      label: 'Cookware',
      keywords: 'cookware frying pan pot pressure cooker kitchen utensil',
    ),
    CategoryIconItem(
      name: 'refrigerator',
      icon: Icons.kitchen_outlined,
      label: 'Refrigerator',
      keywords: 'refrigerator fridge freezer double door kitchen',
    ),
    CategoryIconItem(
      name: 'microwave',
      icon: Icons.microwave_outlined,
      label: 'Microwave / Oven',
      keywords: 'microwave oven otg grill baking heating',
    ),
    CategoryIconItem(
      name: 'water-purifier',
      icon: Icons.water_drop_outlined,
      label: 'Water Purifier',
      keywords: 'water purifier ro uv filter dispenser drinking',
    ),
    CategoryIconItem(
      name: 'kettle',
      icon: Icons.coffee_maker_outlined,
      label: 'Electric Kettle',
      keywords: 'kettle electric tea coffee maker hot pot boiler',
    ),

    // 2. Cooling & Climate
    CategoryIconItem(
      name: 'wind',
      icon: Icons.air_outlined,
      label: 'Ceiling / Table Fan',
      keywords: 'fan ceiling fan table fan pedestal fan wind air cooling',
    ),
    CategoryIconItem(
      name: 'ac',
      icon: Icons.ac_unit_outlined,
      label: 'Air Conditioner',
      keywords: 'ac air conditioner split inverter cooling cold',
    ),
    CategoryIconItem(
      name: 'air-cooler',
      icon: Icons.mode_fan_off_outlined,
      label: 'Air Cooler',
      keywords: 'air cooler room cooler desert water air cooling',
    ),

    // 3. Laundry & Garment Care
    CategoryIconItem(
      name: 'washing-machine',
      icon: Icons.local_laundry_service_outlined,
      label: 'Washing Machine',
      keywords: 'washing machine laundry washer top load front load dryer',
    ),
    CategoryIconItem(
      name: 'iron',
      icon: Icons.iron_outlined,
      label: 'Iron Box',
      keywords: 'iron box steam dry garment press clothes cloth laundry',
    ),
    CategoryIconItem(
      name: 'sewing-machine',
      icon: Icons.precision_manufacturing_outlined,
      label: 'Sewing Machine',
      keywords: 'sewing machine tailoring tailor stitching cloth embroidery',
    ),
    CategoryIconItem(
      name: 'shirt',
      icon: Icons.checkroom_outlined,
      label: 'Textiles & Sarees',
      keywords: 'shirt clothes dress textiles sarees garments apparel checkroom hanger',
    ),

    // 4. Home Entertainment & Audio/Visual
    CategoryIconItem(
      name: 'tv',
      icon: Icons.tv_outlined,
      label: 'Smart / LED TV',
      keywords: 'tv television led smart tv display monitor screen entertainment',
    ),
    CategoryIconItem(
      name: 'speaker',
      icon: Icons.speaker_outlined,
      label: 'Audio & Speakers',
      keywords: 'speaker sound music audio soundbar home theatre bluetooth party',
    ),
    CategoryIconItem(
      name: 'radio',
      icon: Icons.radio_outlined,
      label: 'Radio / Transistor',
      keywords: 'radio fm transistor audio player tuner vintage',
    ),
    CategoryIconItem(
      name: 'headphones',
      icon: Icons.headphones_outlined,
      label: 'Headphones',
      keywords: 'headphones earphones earbuds tws audio music wireless',
    ),

    // 5. Home Utility & Lighting
    CategoryIconItem(
      name: 'lightbulb',
      icon: Icons.lightbulb_outlined,
      label: 'Lighting & LEDs',
      keywords: 'lightbulb light bulb electricity led tube lamp illumination idea',
    ),
    CategoryIconItem(
      name: 'torch',
      icon: Icons.flashlight_on_outlined,
      label: 'Emergency Lantern',
      keywords: 'torch flashlight emergency light solar lamp lantern rechargeable',
    ),
    CategoryIconItem(
      name: 'water-heater',
      icon: Icons.shower_outlined,
      label: 'Geyser / Water Heater',
      keywords: 'water heater geyser bath shower hot instant solar',
    ),
    CategoryIconItem(
      name: 'clock',
      icon: Icons.schedule_outlined,
      label: 'Wall Clock',
      keywords: 'clock wall clock timepiece time digital analog',
    ),
    CategoryIconItem(
      name: 'vacuum',
      icon: Icons.cleaning_services_outlined,
      label: 'Vacuum & Cleaning',
      keywords: 'vacuum cleaner floor cleaning clean home broom',
    ),
    CategoryIconItem(
      name: 'tools',
      icon: Icons.handyman_outlined,
      label: 'Power Tools & Hardware',
      keywords: 'tools drill machine repair handyman hardware power',
    ),

    // 6. Furniture & Bedding
    CategoryIconItem(
      name: 'chair',
      icon: Icons.chair_outlined,
      label: 'Chairs & Plastic Ware',
      keywords: 'chair furniture seat table plastic chair dining',
    ),
    CategoryIconItem(
      name: 'sofa',
      icon: Icons.weekend_outlined,
      label: 'Sofa & Living',
      keywords: 'sofa couch living room set furniture lounge',
    ),
    CategoryIconItem(
      name: 'bed',
      icon: Icons.bed_outlined,
      label: 'Cots & Beds',
      keywords: 'bed cot wooden steel cot bedroom furniture',
    ),
    CategoryIconItem(
      name: 'bedding',
      icon: Icons.king_bed_outlined,
      label: 'Mattresses & Bedding',
      keywords: 'mattress bedding bedsheet blanket pillow foam comforter',
    ),
    CategoryIconItem(
      name: 'cupboard',
      icon: Icons.door_sliding_outlined,
      label: 'Almirah & Wardrobe',
      keywords: 'cupboard almirah wardrobe steel bureau closet storage',
    ),
    CategoryIconItem(
      name: 'luggage',
      icon: Icons.luggage_outlined,
      label: 'Trolley & Luggage',
      keywords: 'luggage trolley bag suitcase travel backpack bag',
    ),

    // 7. Personal Electronics & General
    CategoryIconItem(
      name: 'phone',
      icon: Icons.phone_android_outlined,
      label: 'Mobile Phones',
      keywords: 'phone mobile android smartphone screen electronics 5g',
    ),
    CategoryIconItem(
      name: 'watch',
      icon: Icons.watch_outlined,
      label: 'Smart Watches',
      keywords: 'watch smart watch digital wrist wearable time',
    ),
    CategoryIconItem(
      name: 'laptop',
      icon: Icons.laptop_outlined,
      label: 'Laptops & Tablets',
      keywords: 'laptop computer macbook pc tablet screen office',
    ),
    CategoryIconItem(
      name: 'shopping-bag',
      icon: Icons.shopping_bag_outlined,
      label: 'Store Offers & Bundles',
      keywords: 'bag shopping purchase item store combo package bundle',
    ),
    CategoryIconItem(
      name: 'inventory',
      icon: Icons.inventory_2_outlined,
      label: 'General Products',
      keywords: 'inventory package box general miscellaneous item goods',
    ),
  ];

  static final Map<String, IconData> _iconMap = {
    for (final item in availableIcons) item.name: item.icon,
    // Aliases & legacy mappings for backward compatibility
    'kitchen': Icons.kitchen_outlined,
    'fan': Icons.air_outlined,
    'cooler': Icons.mode_fan_off_outlined,
    'washing': Icons.local_laundry_service_outlined,
    'sound': Icons.speaker_outlined,
    'audio': Icons.speaker_outlined,
    'lighting': Icons.lightbulb_outlined,
    'light': Icons.lightbulb_outlined,
    'emergency-light': Icons.flashlight_on_outlined,
    'geyser': Icons.shower_outlined,
    'mattress': Icons.king_bed_outlined,
    'almirah': Icons.door_sliding_outlined,
    'wardrobe': Icons.door_sliding_outlined,
    'mobile': Icons.phone_android_outlined,
    'smart-tv': Icons.tv_outlined,
    'grinder': Icons.blender_outlined,
    'mixer': Icons.blender_outlined,
    'apparel': Icons.checkroom_outlined,
    'clothes': Icons.checkroom_outlined,
    'book': Icons.book_outlined,
    'toy': Icons.toys_outlined,
  };

  /// Returns the corresponding [IconData] for a category icon name.
  /// Falls back to [Icons.inventory_2_outlined] if the icon name is not found.
  static IconData getIcon(String? iconName) {
    if (iconName == null || iconName.isEmpty) {
      return Icons.inventory_2_outlined;
    }
    return _iconMap[iconName] ?? Icons.inventory_2_outlined;
  }
}
