import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product.dart';
import 'scanner_screen.dart';
import 'add_product_screen.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  final CollectionReference _productsCollection = FirebaseFirestore.instance
      .collection('products');

  // Sepetteki ürünlerin listesi
  final List<Product> _cart = [];
  bool _isProcessing = false;

  double get _totalPrice {
    return _cart.fold(0.0, (total, item) => total + item.salePrice);
  }

  void _scanBarcode() async {
    final String? scannedBarcode = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (context) => const ScannerScreen()),
    );

    if (scannedBarcode != null && mounted) {
      _addProductToCart(scannedBarcode);
    }
  }

  Future<void> _addProductToCart(String barcode) async {
    setState(() => _isProcessing = true);

    try {
      final querySnapshot = await _productsCollection
          .where('barcode', isEqualTo: barcode)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final product = Product.fromFirestore(querySnapshot.docs.first);

        // Stok kontrolü
        final int inCartCount = _cart.where((p) => p.barcode == barcode).length;
        if (product.stockQuantity - inCartCount > 0) {
          setState(() {
            _cart.add(product);
          });
        } else {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${product.name} için yeterli stok yok! (Stok: ${product.stockQuantity})',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
      } else {
        // Ürün bulunamadı, ekleme formunu aç (barkodla birlikte)
        if (!mounted) return;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => AddProductScreen(initialBarcode: barcode),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Hata: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  void _removeFromCart(int index) {
    setState(() {
      _cart.removeAt(index);
    });
  }

  void _clearCart() {
    setState(() {
      _cart.clear();
    });
  }

  Future<void> _completeSale() async {
    if (_cart.isEmpty) return;

    setState(() => _isProcessing = true);

    try {
      // Satışı tamamla işlemi (Firebase transaction veya batch)
      WriteBatch batch = FirebaseFirestore.instance.batch();

      // Sepetteki her ürün için azaltılacak miktarları sayalım
      Map<String, int> barcodeCounts = {};
      for (var p in _cart) {
        barcodeCounts[p.barcode] = (barcodeCounts[p.barcode] ?? 0) + 1;
      }

      for (var barcode in barcodeCounts.keys) {
        var qty = barcodeCounts[barcode]!;
        var pQuery = await _productsCollection
            .where('barcode', isEqualTo: barcode)
            .limit(1)
            .get();
        if (pQuery.docs.isNotEmpty) {
          var docRef = pQuery.docs.first.reference;
          // Mevcut veriyi alıp güncelleyelim
          var data = pQuery.docs.first.data() as Map<String, dynamic>;
          int currentStock = data['stockQuantity'] ?? 0;
          int currentSoldCount = data['soldCount'] ?? 0;

          batch.update(docRef, {
            'stockQuantity': currentStock - qty,
            'soldCount': currentSoldCount + qty,
          });
        }
      }

      await batch.commit();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Satış Başarıyla Tamamlandı!'),
          backgroundColor: Colors.green,
        ),
      );

      _clearCart();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Satış işlemi başarısız: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kasa / Satış (Sepet)'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          if (_cart.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              tooltip: 'Sepeti Temizle',
              onPressed: _clearCart,
            ),
        ],
      ),
      body: _isProcessing && _cart.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: _cart.isEmpty
                      ? const Center(
                          child: Text(
                            'Sepet Boş.\nBarkod okutarak ürün ekleyin.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 16, color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
                          itemCount: _cart.length,
                          itemBuilder: (context, index) {
                            final product = _cart[index];
                            return Card(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              child: ListTile(
                                leading: CircleAvatar(
                                  backgroundColor: Theme.of(
                                    context,
                                  ).colorScheme.primaryContainer,
                                  child: const Icon(Icons.shopping_bag),
                                ),
                                title: Text(
                                  product.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                subtitle: Text('Barkod: ${product.barcode}'),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '₺${product.salePrice.toStringAsFixed(2)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    IconButton(
                                      icon: const Icon(
                                        Icons.remove_circle,
                                        color: Colors.red,
                                      ),
                                      onPressed: () => _removeFromCart(index),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                // Alt Kısım: Toplam Tutar ve Satışı Tamamla Butonu
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(20),
                    ),
                    boxShadow: const [
                      BoxShadow(color: Colors.black12, blurRadius: 10),
                    ],
                  ),
                  child: SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Toplam Tutar:',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              '₺${_totalPrice.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  backgroundColor: Theme.of(
                                    context,
                                  ).colorScheme.primary,
                                  foregroundColor: Theme.of(
                                    context,
                                  ).colorScheme.onPrimary,
                                ),
                                onPressed: _isProcessing ? null : _scanBarcode,
                                icon: const Icon(Icons.qr_code_scanner),
                                label: const Text(
                                  'Ürün Okut',
                                  style: TextStyle(fontSize: 16),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  backgroundColor: Colors.green.shade700,
                                  foregroundColor: Colors.white,
                                ),
                                onPressed: (_cart.isEmpty || _isProcessing)
                                    ? null
                                    : _completeSale,
                                icon: const Icon(Icons.check_circle),
                                label: const Text(
                                  'Tamamla',
                                  style: TextStyle(fontSize: 16),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
