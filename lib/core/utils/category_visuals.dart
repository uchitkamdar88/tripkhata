import 'package:material_ui/material_ui.dart';

import '../../domain/models/enums.dart';

/// Maps domain categories and payment modes to Material icons.
class CategoryVisuals {
  const CategoryVisuals._();

  static IconData iconForCategory(ExpenseCategory category) {
    return switch (category) {
      ExpenseCategory.food => Icons.restaurant_outlined,
      ExpenseCategory.stay => Icons.hotel_outlined,
      ExpenseCategory.transport => Icons.directions_car_outlined,
      ExpenseCategory.fuelToll => Icons.local_gas_station_outlined,
      ExpenseCategory.tickets => Icons.confirmation_number_outlined,
      ExpenseCategory.groceries => Icons.local_grocery_store_outlined,
      ExpenseCategory.shopping => Icons.shopping_bag_outlined,
      ExpenseCategory.other => Icons.receipt_long_outlined,
    };
  }

  static IconData iconForPaymentMode(PaymentMode mode) {
    return switch (mode) {
      PaymentMode.cash => Icons.payments_outlined,
      PaymentMode.upi => Icons.qr_code_2_outlined,
      PaymentMode.card => Icons.credit_card_outlined,
    };
  }
}
