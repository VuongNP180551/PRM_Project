import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:url_launcher/url_launcher.dart';

void main() {
  runApp(const MyApp());
}

class Product {
  final int id;
  final String name;
  final double price;
  final String imageUrl;

  Product({required this.id, required this.name, required this.price, required this.imageUrl});
}

final List<Product> kDummyProducts = [
  Product(id: 1, name: 'Premium Leather Wallet', price: 10000, imageUrl: 'https://via.placeholder.com/150'),
  Product(id: 2, name: 'Classic Aviator Sunglasses', price: 10000, imageUrl: 'https://via.placeholder.com/150'),
  Product(id: 3, name: 'Automatic Mechanical Watch', price: 10000, imageUrl: 'https://via.placeholder.com/150'),
  Product(id: 4, name: 'Silk Tie set', price: 10000, imageUrl: 'https://via.placeholder.com/150'),
];

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Aura Accessories',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.amber),
        useMaterial3: true,
      ),
      home: const ProductListScreen(),
    );
  }
}

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final List<Product> _cart = [];

  void _addToCart(Product product) {
    setState(() {
      _cart.add(product);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${product.name} added to cart!'), duration: const Duration(seconds: 1)),
    );
  }

  void _openCart() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => CartScreen(cartItems: _cart)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Aura Accessories'),
        actions: [
          IconButton(
            icon: Badge(
              label: Text(_cart.length.toString()),
              isLabelVisible: _cart.isNotEmpty,
              child: const Icon(Icons.shopping_cart),
            ),
            onPressed: _openCart,
          )
        ],
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.75,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        itemCount: kDummyProducts.length,
        itemBuilder: (context, index) {
          final product = kDummyProducts[index];
          return Card(
            elevation: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Image.network(product.imageUrl, fit: BoxFit.cover),
                ),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product.name, style: const TextStyle(fontWeight: FontWeight.bold), maxLines: 2, overflow: TextOverflow.ellipsis),
                      const SizedBox(height: 4),
                      Text('${product.price.toStringAsFixed(0)} VND', style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () => _addToCart(product),
                        child: const Text('Add to Cart'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class CartScreen extends StatefulWidget {
  final List<Product> cartItems;
  const CartScreen({super.key, required this.cartItems});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  bool _isLoading = false;

  double get _totalPrice {
    return widget.cartItems.fold(0, (sum, item) => sum + item.price);
  }

  Future<void> _checkoutPayos() async {
    if (widget.cartItems.isEmpty) return;
    setState(() => _isLoading = true);
    
    try {
      final itemsMap = <int, int>{};
      for (var item in widget.cartItems) {
        itemsMap[item.id] = (itemsMap[item.id] ?? 0) + 1;
      }
      
      final orderItems = itemsMap.entries.map((e) {
        final prod = kDummyProducts.firstWhere((p) => p.id == e.key);
        return {
          "product_id": prod.id,
          "quantity": e.value,
          "unit_price": prod.price
        };
      }).toList();

      // Ensure mock user auth since backend routes are protected
      const mockToken = "mock_token"; // In a real app, this comes from login
      
      // Since backend doesn't actually validate "mock_token" properly in the code I generated for this demo (it needs a real JWT). Wait, authMiddleware uses jwt.verify.
      // Actually, for this demo we'll just bypass or if auth fails, we should handle it. 
      // But let's assume we need to hit a public endpoint or we need to login first.
      // Wait, let's login first to get a token!
      
      // Let's create a test user and login
      final baseUrl = 'http://localhost:5000/api';
      var token = "";
      
      try {
        await http.post(
          Uri.parse('\$baseUrl/auth/register'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            "email": "test@example.com",
            "password": "password",
            "full_name": "Test User"
          })
        );
      } catch (e) {
        // ignore if already registered
      }
      
      final loginRes = await http.post(
        Uri.parse('\$baseUrl/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          "email": "test@example.com",
          "password": "password"
        })
      );
      
      if (loginRes.statusCode == 200) {
        token = jsonDecode(loginRes.body)['token'];
      }
      
      final response = await http.post(
        Uri.parse('\$baseUrl/payment/create-payos'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer \$token'
        },
        body: jsonEncode({
          "address_id": null,
          "total_amount": _totalPrice,
          "payment_method": "PAYOS",
          "items": orderItems
        }),
      );

      if (response.statusCode == 201) {
        final data = jsonDecode(response.body);
        final checkoutUrl = data['checkoutUrl'];
        if (checkoutUrl != null) {
          final uri = Uri.parse(checkoutUrl);
          if (await canLaunchUrl(uri)) {
            await launchUrl(uri, mode: LaunchMode.externalApplication);
          } else {
             if (mounted) {
               ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open payment link')));
             }
          }
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed to create payment: \${response.body}')));
        }
      }
    } catch (e) {
       if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: \$e')));
       }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Your Cart')),
      body: widget.cartItems.isEmpty
          ? const Center(child: Text('Cart is empty'))
          : Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    itemCount: widget.cartItems.length,
                    itemBuilder: (context, index) {
                      final item = widget.cartItems[index];
                      return ListTile(
                        leading: Image.network(item.imageUrl, width: 50, height: 50, fit: BoxFit.cover),
                        title: Text(item.name),
                        trailing: Text('\${item.price.toStringAsFixed(0)} VND'),
                      );
                    },
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4, offset: const Offset(0, -2))]
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Total: \${_totalPrice.toStringAsFixed(0)} VND', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      ElevatedButton(
                        onPressed: _isLoading ? null : _checkoutPayos,
                        style: ElevatedButton.styleFrom(backgroundColor: Theme.of(context).primaryColor, foregroundColor: Colors.white),
                        child: _isLoading 
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                          : const Text('Checkout PayOS'),
                      )
                    ],
                  ),
                )
              ],
            ),
    );
  }
}
