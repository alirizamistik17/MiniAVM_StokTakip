import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/product.dart';
import 'add_product_screen.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  final CollectionReference _productsCollection = FirebaseFirestore.instance
      .collection('products');

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Stok Yönetimi'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          bottom: const TabBar(
            tabs: [
              Tab(icon: Icon(Icons.inventory), text: 'Tüm Ürünler'),
              Tab(icon: Icon(Icons.warning_amber), text: 'Kritik Stok'),
              Tab(icon: Icon(Icons.star), text: 'Çok Satanlar'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            // Tüm Ürünler
            _buildProductList(
              _productsCollection
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
            ),
            // Kritik Stok (stok adedi 10'dan az olanlar)
            _buildProductList(
              _productsCollection
                  .where('stockQuantity', isLessThan: 10)
                  .orderBy('stockQuantity')
                  .snapshots(),
              emptyMessage: 'Kritik seviyede stok yok. Harika!',
            ),
            // Çok Satanlar (satış sayısına göre sıralı)
            _buildProductList(
              _productsCollection
                  .orderBy('soldCount', descending: true)
                  .limit(20)
                  .snapshots(),
              emptyMessage: 'Henüz satış yapılmamış.',
              showSoldCount: true,
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const AddProductScreen()),
            );
          },
          icon: const Icon(Icons.add),
          label: const Text('Yeni Ürün'),
        ),
      ),
    );
  }

  Widget _buildProductList(
    Stream<QuerySnapshot> stream, {
    String? emptyMessage,
    bool showSoldCount = false,
  }) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Hata: ${snapshot.error}'));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data?.docs ?? [];

        if (docs.isEmpty) {
          return Center(
            child: Text(
              emptyMessage ?? 'Hiç ürün bulunamadı.',
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
          );
        }

        return ListView.builder(
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final product = Product.fromFirestore(docs[index]);

            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: product.stockQuantity < 10
                      ? Colors.red.shade100
                      : Colors.blue.shade100,
                  foregroundColor: product.stockQuantity < 10
                      ? Colors.red
                      : Colors.blue,
                  child: const Icon(Icons.inventory_2),
                ),
                title: Text(
                  product.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Barkod: ${product.barcode}'),
                    Text(
                      'Stok: ${product.stockQuantity}',
                      style: TextStyle(
                        color: product.stockQuantity < 10
                            ? Colors.red
                            : Colors.black87,
                        fontWeight: product.stockQuantity < 10
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                    if (showSoldCount)
                      Text(
                        'Toplam Satış: ${product.soldCount}',
                        style: const TextStyle(color: Colors.deepOrange),
                      ),
                  ],
                ),
                trailing: Text(
                  '₺${product.salePrice.toStringAsFixed(2)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.green,
                  ),
                ),
                isThreeLine: true,
              ),
            );
          },
        );
      },
    );
  }
}
