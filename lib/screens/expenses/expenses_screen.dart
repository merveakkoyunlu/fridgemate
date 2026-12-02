import 'package:material_ui/material_ui.dart';

import '../../widgets/module_placeholder.dart';

class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const ModulePlaceholder(
      title: 'Giderler',
      heading: 'Gider Yönetimi',
      description: 'Ortak harcamaları ve borçları takip edin.',
      icon: Icons.account_balance_wallet_outlined,
    );
  }
}
