import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class CartItem {
  final String productId;
  final String businessId;
  final String name;
  final double price;
  final double discount;
  final String? imageUrl;
  final String? category;
  int quantity;

  CartItem({
    required this.productId,
    required this.businessId,
    required this.name,
    required this.price,
    this.discount = 0,
    this.imageUrl,
    this.category,
    this.quantity = 1,
  });

  double get discountedPrice => price * (1 - (discount / 100));
  double get total => discountedPrice * quantity;
}

class CartService extends ChangeNotifier {
  final Map<String, CartItem> _items = {};
  String? _currentBusinessId;
  String? _currentBusinessName;

  Map<String, CartItem> get items => _items;
  
  String? get currentBusinessId => _currentBusinessId;
  String? get currentBusinessName => _currentBusinessName;

  bool get isEmpty => _items.isEmpty;
  bool get isNotEmpty => _items.isNotEmpty;

  int get itemCount {
    int count = 0;
    _items.forEach((key, item) => count += item.quantity);
    return count;
  }

  double get totalAmount {
    double total = 0.0;
    _items.forEach((key, item) => total += item.total);
    return total;
  }

  void setBusiness(String id, String name) {
    if (_currentBusinessId != null && _currentBusinessId != id) {
      // Logic for changing business could go here (e.g. clear cart or warn)
      // For now, we'll auto-clear if business changes to avoid conflict
      clear();
    }
    _currentBusinessId = id;
    _currentBusinessName = name;
    notifyListeners();
  }

  void addItem({
    required String productId,
    required String businessId,
    required String name,
    required double price,
    String? businessName,
    double discount = 0,
    String? imageUrl,
    String? category,
  }) {
    if (_currentBusinessId != null && _currentBusinessId != businessId) {
       // Identify distinct business logic (could throw or clear)
       // For safety in this MVP, we enforce single business
       return; 
    }
    _currentBusinessId = businessId;
    if (businessName != null) _currentBusinessName = businessName;

    if (_items.containsKey(productId)) {
      _items[productId]!.quantity += 1;
    } else {
      _items[productId] = CartItem(
        productId: productId,
        businessId: businessId,
        name: name,
        price: price,
        discount: discount,
        imageUrl: imageUrl,
        category: category,
      );
    }
    notifyListeners();
  }

  void removeSingleItem(String productId) {
    if (!_items.containsKey(productId)) return;

    if (_items[productId]!.quantity > 1) {
      _items[productId]!.quantity -= 1;
    } else {
      _items.remove(productId);
    }
    notifyListeners();
  }

  void removeItem(String productId) {
    _items.remove(productId);
    notifyListeners();
  }

  void clear() {
    _items.clear();
    _currentBusinessId = null;
    _currentBusinessName = null;
    notifyListeners();
  }
}
