import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/shopping_item_model.dart';

class ShoppingItemInput {
  final String name;
  final String quantity;

  const ShoppingItemInput({required this.name, required this.quantity});
}

class ShoppingItemForm extends StatefulWidget {
  final ShoppingItemModel? item;

  const ShoppingItemForm({super.key, this.item});

  @override
  State<ShoppingItemForm> createState() => _ShoppingItemFormState();
}

class _ShoppingItemFormState extends State<ShoppingItemForm> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _quantityController;

  bool get _isEditing => widget.item != null;

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(text: widget.item?.name ?? '');

    _quantityController = TextEditingController(
      text: widget.item?.quantity ?? '',
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _quantityController.dispose();

    super.dispose();
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Ürün adı boş bırakılamaz.';
    }

    try {
      ShoppingItemModel.validateName(value);
      return null;
    } on FormatException catch (error) {
      return error.message.toString();
    }
  }

  String? _validateQuantity(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Miktar boş bırakılamaz.';
    }

    try {
      ShoppingItemModel.validateQuantity(value);
      return null;
    } on FormatException catch (error) {
      return error.message.toString();
    }
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    Navigator.of(context).pop(
      ShoppingItemInput(
        name: _nameController.text.trim(),
        quantity: _quantityController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.softLavender,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _isEditing ? Icons.edit_outlined : Icons.add_shopping_cart,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(_isEditing ? 'Ürünü Düzenle' : 'Yeni Ürün Ekle'),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _isEditing
                    ? 'Ürün bilgilerini güncelleyebilirsiniz.'
                    : 'Ortak alışveriş listenize yeni bir ihtiyaç ekleyin.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                autofocus: !_isEditing,
                maxLength: ShoppingItemModel.maxNameLength,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Ürün adı',
                  hintText: 'Örn. Süt',
                  prefixIcon: Icon(Icons.shopping_basket_outlined),
                ),
                validator: _validateName,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _quantityController,
                maxLength: ShoppingItemModel.maxQuantityLength,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Miktar',
                  hintText: 'Örn. 2 litre, 1 paket',
                  prefixIcon: Icon(Icons.inventory_2_outlined),
                ),
                validator: _validateQuantity,
                onFieldSubmitted: (_) => _submit(),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Vazgeç'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: Text(_isEditing ? 'Kaydet' : 'Ürün Ekle'),
        ),
      ],
    );
  }
}
