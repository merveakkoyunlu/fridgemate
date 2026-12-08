
import 'package:material_ui/material_ui.dart';

import '../../data/turkey_locations.dart';
import '../../models/roommate_search_preferences.dart';

class RoommateSearchScreen extends StatefulWidget {
  final RoommateSearchPreferences? initialPreferences;

  const RoommateSearchScreen({
    super.key,
    this.initialPreferences,
  });

  @override
  State<RoommateSearchScreen> createState() =>
      _RoommateSearchScreenState();
}

class _RoommateSearchScreenState
    extends State<RoommateSearchScreen> {

  final _formKey = GlobalKey<FormState>();

  final _minBudgetController = TextEditingController();
  final _maxBudgetController = TextEditingController();

  int? _selectedCity;
  String? _selectedDistrict;
  HousingStatus? _housingStatus;

  @override
  void initState() {
    super.initState();

    final preferences = widget.initialPreferences;

    if (preferences != null) {
      _selectedCity = preferences.cityCode;
      _selectedDistrict = preferences.district;

      _minBudgetController.text =
          preferences.minBudget.toString();

      _maxBudgetController.text =
          preferences.maxBudget.toString();

      _housingStatus = preferences.housingStatus;
    }
  }

  // Kullanılmayan controller nesnelerini temizle
  @override
  void dispose() {
    _minBudgetController.dispose();
    _maxBudgetController.dispose();
    super.dispose();
  }

  // Seçilen şehre ait ilçeleri getir
  List<String> get _districts {
    return TurkeyLocations.districts[_selectedCity] ?? [];
  }

  // Formdaki bilgileri kontrol et ve önceki ekrana gönder
  void _savePreferences() {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCity == null || _housingStatus == null) {
      return;
    }

    final preferences = RoommateSearchPreferences(
      cityCode: _selectedCity!,
      district: _selectedDistrict,
      minBudget: int.parse(_minBudgetController.text.trim()),
      maxBudget: int.parse(_maxBudgetController.text.trim()),
      housingStatus: _housingStatus!,
    );

    Navigator.pop(context, preferences);
  }

  // Bölüm başlıkları
  Widget _sectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Arama Tercihlerim'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Nasıl bir ev arkadaşı arıyorsun?',
                style: theme.textTheme.headlineSmall,
              ),

              const SizedBox(height: 8),

              const Text(
                'Konum ve bütçe tercihlerini belirleyerek '
                    'sana uygun kişileri bulabilirsin.',
              ),

              const SizedBox(height: 28),

              // KONUM BÖLÜMÜ
              _sectionTitle(
                'Konum Tercihleri',
                Icons.location_on_outlined,
              ),

              const SizedBox(height: 16),

              // Şehir seçimi
              DropdownButtonFormField<int>(
                key: ValueKey(_selectedCity),
                initialValue: _selectedCity,
                isExpanded: true,

                decoration: const InputDecoration(
                  labelText: 'Şehir',
                  border: OutlineInputBorder(),
                ),

                hint: const Text('Şehir seçiniz'),

                items: TurkeyLocations.cities.entries
                    .map((city) {
                  return DropdownMenuItem<int>(
                    value: city.key,
                    child: Text(city.value),
                  );
                }).toList(),

                onChanged: (value) {
                  setState(() {
                    _selectedCity = value;
                    _selectedDistrict = null;
                  });
                },

                validator: (value) {
                  if (value == null) {
                    return 'Lütfen şehir seçiniz.';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 16),

              // İlçe seçimi
              DropdownButtonFormField<String>(
                key: ValueKey('district_$_selectedCity'),
                initialValue: _selectedDistrict ?? '',
                isExpanded: true,

                decoration: const InputDecoration(
                  labelText: 'İlçe',
                  border: OutlineInputBorder(),
                ),

                items: [
                  const DropdownMenuItem<String>(
                    value: '',
                    child: Text('Tüm ilçeler'),
                  ),

                  ..._districts.map((district) {
                    return DropdownMenuItem<String>(
                      value: district,
                      child: Text(district),
                    );
                  }),
                ],

                onChanged: _selectedCity == null
                    ? null
                    : (value) {
                  setState(() {
                    _selectedDistrict =
                    value == '' ? null : value;
                  });
                },
              ),

              const SizedBox(height: 28),
              const Divider(),
              const SizedBox(height: 20),

              // BÜTÇE BÖLÜMÜ
              _sectionTitle(
                'Aylık Kira Bütçesi',
                Icons.account_balance_wallet_outlined,
              ),

              const SizedBox(height: 8),

              const Text(
                'Kişi başına ödeyebileceğin aylık kira tutarı.',
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _minBudgetController,
                keyboardType: TextInputType.number,

                decoration: const InputDecoration(
                  labelText: 'Minimum bütçe',
                  suffixText: 'TL',
                  border: OutlineInputBorder(),
                ),

                validator: (value) {
                  final budget = int.tryParse(
                    value?.trim() ?? '',
                  );

                  if (budget == null || budget < 0) {
                    return 'Geçerli bir bütçe giriniz.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _maxBudgetController,
                keyboardType: TextInputType.number,

                decoration: const InputDecoration(
                  labelText: 'Maksimum bütçe',
                  suffixText: 'TL',
                  border: OutlineInputBorder(),
                ),

                validator: (value) {
                  final maxBudget = int.tryParse(
                    value?.trim() ?? '',
                  );

                  final minBudget = int.tryParse(
                    _minBudgetController.text.trim(),
                  );

                  if (maxBudget == null || maxBudget <= 0) {
                    return 'Geçerli bir bütçe giriniz.';
                  }

                  if (minBudget != null &&
                      maxBudget < minBudget) {
                    return 'Minimum bütçeden küçük olamaz.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 28),
              const Divider(),
              const SizedBox(height: 20),

              // EV ARAMA DURUMU
              _sectionTitle(
                'Ev Arama Durumun',
                Icons.home_outlined,
              ),

              const SizedBox(height: 16),

              DropdownButtonFormField<HousingStatus>(
                initialValue: _housingStatus,
                isExpanded: true,

                decoration: const InputDecoration(
                  labelText: 'Ev arama durumu',
                  border: OutlineInputBorder(),
                ),

                items: const [
                  DropdownMenuItem(
                    value: HousingStatus.hasHome,
                    child: Text(
                      'Evim var, ev arkadaşı arıyorum',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                  DropdownMenuItem(
                    value: HousingStatus.lookingForHome,
                    child: Text(
                      'Ev ve ev arkadaşı arıyorum',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],

                onChanged: (value) {
                  setState(() {
                    _housingStatus = value;
                  });
                },

                validator: (value) {
                  if (value == null) {
                    return 'Lütfen ev arama durumunu seçiniz.';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 32),

              // KAYDET BUTONU
              FilledButton.icon(
                onPressed: _savePreferences,
                icon: const Icon(Icons.save_outlined),
                label: const Text('Tercihleri Kaydet'),
              ),

              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
