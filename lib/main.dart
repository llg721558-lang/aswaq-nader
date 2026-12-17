import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const AswaqNaderApp());
}

class Product {
  String name;
  String barcode;
  String category;
  int wholesale;
  int retail;

  Product({
    required this.name,
    required this.barcode,
    required this.category,
    required this.wholesale,
    required this.retail,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'barcode': barcode,
        'category': category,
        'wholesale': wholesale,
        'retail': retail,
      };

  factory Product.fromJson(Map<String, dynamic> j) => Product(
        name: j['name'] ?? '',
        barcode: j['barcode'] ?? '',
        category: j['category'] ?? 'مواد غذائية أخرى',
        wholesale: (j['wholesale'] ?? 0) as int,
        retail: (j['retail'] ?? 0) as int,
      );
}

class AswaqNaderApp extends StatelessWidget {
  const AswaqNaderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'أسواق نادر',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF102B59),
        fontFamily: 'Arial',
      ),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child!,
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final List<String> cats = [
    'الكل',
    'المشروبات',
    'الحلويات',
    'الشيبسات',
    'الجكاير',
    'المنظفات',
    'العطور',
    'الألبان',
    'البهارات',
    'مواد غذائية أخرى',
  ];

  List<Product> products = [
    Product(name: 'بيبسي', barcode: '6281007001234', category: 'المشروبات', wholesale: 1000, retail: 1250),
    Product(name: 'شوكولاتة', barcode: '6281007002345', category: 'الحلويات', wholesale: 750, retail: 1000),
    Product(name: 'شيبس', barcode: '6281007003456', category: 'الشيبسات', wholesale: 500, retail: 750),
  ];

  String pin = '1234';
  String activeCat = 'الكل';
  String searchQuery = '';
  bool isAdmin = false;
  bool isLoggedIn = false;

  final TextEditingController _barcodeCtrl = TextEditingController();
  final TextEditingController _pinCtrl = TextEditingController();
  Product? _scannedProduct;
  String? _lastScannedCode;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final savedPin = prefs.getString('nadir_pin');
    final savedProducts = prefs.getString('nadir_products');
    setState(() {
      if (savedPin != null) pin = savedPin;
      if (savedProducts != null) {
        final List decoded = jsonDecode(savedProducts);
        products = decoded.map((e) => Product.fromJson(e)).toList();
      }
    });
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('nadir_pin', pin);
    await prefs.setString(
      'nadir_products',
      jsonEncode(products.map((e) => e.toJson()).toList()),
    );
  }

  String _formatMoney(int value) => '$value د.ع';

  void _lookupBarcode(String code) {
    final clean = code.trim();
    if (clean.isEmpty) return;
    _barcodeCtrl.text = clean;
    final found = products.where((p) => p.barcode == clean).toList();
    setState(() {
      _lastScannedCode = clean;
      _scannedProduct = found.isNotEmpty ? found.first : null;
    });
  }

  Future<void> _openScanner() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const BarcodeScannerPage()),
    );
    if (result != null && result.isNotEmpty) {
      _lookupBarcode(result);
    }
  }

  void _openAddOrEditDialog({String? initialBarcode, Product? existing}) {
    if (!isLoggedIn) {
      setState(() => isAdmin = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('أدخل رمز المدير أولاً لإضافة أو تعديل البضاعة')),
      );
      return;
    }
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final codeCtrl = TextEditingController(text: existing?.barcode ?? initialBarcode ?? '');
    final wCtrl = TextEditingController(text: existing != null ? '${existing.wholesale}' : '');
    final rCtrl = TextEditingController(text: existing != null ? '${existing.retail}' : '');
    String selectedCat = existing?.category ?? 'المشروبات';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(existing != null ? 'تعديل بضاعة' : 'إضافة بضاعة جديدة'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: codeCtrl,
                decoration: const InputDecoration(labelText: 'رقم الباركود'),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'اسم البضاعة'),
              ),
              DropdownButtonFormField<String>(
                value: selectedCat,
                decoration: const InputDecoration(labelText: 'القسم'),
                items: cats
                    .where((c) => c != 'الكل')
                    .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                    .toList(),
                onChanged: (v) => selectedCat = v ?? 'مواد غذائية أخرى',
              ),
              TextField(
                controller: wCtrl,
                decoration: const InputDecoration(labelText: 'سعر الجملة (دينار)'),
                keyboardType: TextInputType.number,
              ),
              TextField(
                controller: rCtrl,
                decoration: const InputDecoration(labelText: 'سعر المفرد (دينار)'),
                keyboardType: TextInputType.number,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              final code = codeCtrl.text.trim();
              final w = int.tryParse(wCtrl.text.trim());
              final r = int.tryParse(rCtrl.text.trim());
              if (name.isEmpty || code.isEmpty || w == null || r == null) return;

              setState(() {
                final idx = products.indexWhere((p) => p.barcode == code);
                final item = Product(
                  name: name,
                  barcode: code,
                  category: selectedCat,
                  wholesale: w,
                  retail: r,
                );
                if (idx >= 0) {
                  products[idx] = item;
                } else {
                  products.add(item);
                }
                if (_lastScannedCode == code) _scannedProduct = item;
              });
              await _saveData();
              if (mounted) Navigator.pop(ctx);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = products.where((p) {
      final matchCat = activeCat == 'الكل' || p.category == activeCat;
      final q = searchQuery.trim().toLowerCase();
      final matchQ = q.isEmpty ||
          p.name.toLowerCase().contains(q) ||
          p.barcode.toLowerCase().contains(q);
      return matchCat && matchQ;
    }).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF3F6FB),
      appBar: AppBar(
        backgroundColor: const Color(0xFF102B59),
        foregroundColor: Colors.white,
        title: const Text('🛒 أسواق نادر'),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => isAdmin = !isAdmin),
            icon: Icon(isAdmin ? Icons.home : Icons.lock, color: Colors.white),
            label: Text(
              isAdmin ? 'الرئيسية' : 'الإدارة',
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
      body: isAdmin ? _buildAdminView() : _buildHomeView(filtered),
    );
  }

  Widget _buildHomeView(List<Product> filtered) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('📷 مسح الباركود', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                ElevatedButton.icon(
                  onPressed: _openScanner,
                  icon: const Icon(Icons.qr_code_scanner),
                  label: const Text('فتح الكاميرا ومسح الباركود'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1769E8),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _barcodeCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          hintText: 'أدخل الباركود يدوياً',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: () => _lookupBarcode(_barcodeCtrl.text),
                      child: const Text('بحث'),
                    ),
                  ],
                ),
                if (_lastScannedCode != null) ...[
                  const SizedBox(height: 12),
                  _scannedProduct != null
                      ? Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0FDF4),
                            border: Border.all(color: Colors.green),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('✅ ${_scannedProduct!.name}',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              Text('القسم: ${_scannedProduct!.category} | الباركود: ${_scannedProduct!.barcode}'),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(child: Text('الجملة: ${_formatMoney(_scannedProduct!.wholesale)}',
                                      style: const TextStyle(fontWeight: FontWeight.bold))),
                                  Expanded(child: Text('المفرد: ${_formatMoney(_scannedProduct!.retail)}',
                                      style: const TextStyle(fontWeight: FontWeight.bold))),
                                ],
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton(
                                onPressed: () => _openAddOrEditDialog(existing: _scannedProduct),
                                child: const Text('✏️ تعديل السعر أو الاسم'),
                              ),
                            ],
                          ),
                        )
                      : Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFBEB),
                            border: Border.all(color: Colors.amber),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text('⚠️ البضاعة غير مسجلة ($_lastScannedCode)',
                                  style: const TextStyle(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 8),
                              ElevatedButton.icon(
                                onPressed: () => _openAddOrEditDialog(initialBarcode: _lastScannedCode),
                                icon: const Icon(Icons.add),
                                label: const Text('إضافة هذه البضاعة الآن'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          onChanged: (v) => setState(() => searchQuery = v),
          decoration: const InputDecoration(
            filled: true,
            fillColor: Colors.white,
            prefixIcon: Icon(Icons.search),
            hintText: 'ابحث باسم المادة أو الباركود...',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: cats.map((c) {
            final active = c == activeCat;
            return ChoiceChip(
              label: Text(c),
              selected: active,
              onSelected: (_) => setState(() => activeCat = c),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        ...filtered.map(
          (p) => Card(
            child: ListTile(
              title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${p.category} • ${p.barcode}\nجملة: ${_formatMoney(p.wholesale)} | مفرد: ${_formatMoney(p.retail)}'),
              isThreeLine: true,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAdminView() {
    if (!isLoggedIn) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🔐 دخول المدير', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const Text('الرمز التجريبي: 1234', style: TextStyle(color: Colors.grey)),
                const SizedBox(height: 12),
                TextField(
                  controller: _pinCtrl,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'الرمز السري', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () {
                    if (_pinCtrl.text.trim() == pin) {
                      setState(() => isLoggedIn = true);
                      _pinCtrl.clear();
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('الرمز غير صحيح')),
                      );
                    }
                  },
                  child: const Text('دخول'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        ElevatedButton.icon(
          onPressed: () => _openAddOrEditDialog(),
          icon: const Icon(Icons.add),
          label: const Text('إضافة بضاعة جديدة'),
        ),
        const SizedBox(height: 10),
        ...products.asMap().entries.map((entry) {
          final i = entry.key;
          final p = entry.value;
          return Card(
            child: ListTile(
              title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${p.barcode} • جملة: ${_formatMoney(p.wholesale)} | مفرد: ${_formatMoney(p.retail)}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () => _openAddOrEditDialog(existing: p),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: () async {
                      setState(() => products.removeAt(i));
                      await _saveData();
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class BarcodeScannerPage extends StatefulWidget {
  const BarcodeScannerPage({super.key});

  @override
  State<BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<BarcodeScannerPage> {
  bool _returned = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('وجّه الكاميرا نحو الباركود')),
      body: MobileScanner(
        onDetect: (capture) {
          if (_returned) return;
          final barcodes = capture.barcodes;
          if (barcodes.isNotEmpty && barcodes.first.rawValue != null) {
            _returned = true;
            Navigator.pop(context, barcodes.first.rawValue);
          }
        },
      ),
    );
  }
}
