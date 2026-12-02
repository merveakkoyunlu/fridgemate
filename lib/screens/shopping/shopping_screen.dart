import 'package:material_ui/material_ui.dart';

import '../../widgets/module_placeholder.dart';

class ShoppingScreen extends StatelessWidget {
  const ShoppingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModulePlaceholder(
      title: 'Alışveriş',
      heading: 'Alışveriş Listesi',
      description: 'Ortak alışveriş ihtiyaçlarınızı yönetin.',
      icon: Icons.shopping_cart_outlined,
    );
  }
}
