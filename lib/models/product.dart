import 'package:cloud_firestore/cloud_firestore.dart';

class Product {
  final String id;
  final String name;
  final String barcode;
  final double purchasePrice; // Geliş fiyatı
  final double taxRate; // Vergi Oranı (%)
  final double salePrice; // Satış fiyatı
  final int stockQuantity; // Stok adedi
  final int soldCount; // Satış sayısı (Çok satanlar için)
  final Timestamp? createdAt;

  Product({
    required this.id,
    required this.name,
    required this.barcode,
    required this.purchasePrice,
    required this.taxRate,
    required this.salePrice,
    required this.stockQuantity,
    this.soldCount = 0,
    this.createdAt,
  });

  factory Product.fromFirestore(DocumentSnapshot doc) {
    Map data = doc.data() as Map<String, dynamic>;
    return Product(
      id: doc.id,
      name: data['name'] ?? 'İsimsiz Ürün',
      barcode: data['barcode'] ?? '',
      purchasePrice: (data['purchasePrice'] ?? 0.0).toDouble(),
      taxRate: (data['taxRate'] ?? 0.0).toDouble(),
      salePrice: (data['salePrice'] ?? 0.0).toDouble(),
      stockQuantity: data['stockQuantity'] ?? 0,
      soldCount: data['soldCount'] ?? 0,
      createdAt: data['createdAt'] as Timestamp?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'barcode': barcode,
      'purchasePrice': purchasePrice,
      'taxRate': taxRate,
      'salePrice': salePrice,
      'stockQuantity': stockQuantity,
      'soldCount': soldCount,
      'createdAt': createdAt ?? FieldValue.serverTimestamp(),
    };
  }
}
