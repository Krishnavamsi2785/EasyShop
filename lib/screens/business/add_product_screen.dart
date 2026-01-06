import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:excel/excel.dart' hide Border;
import '../../services/auth_service.dart';
import '../../services/db_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/custom_text_field.dart';
import '../../widgets/premium_card.dart';

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  bool _isLoading = false;

  final _manualFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _priceController = TextEditingController();
  final _discountController = TextEditingController();
  final _colorController = TextEditingController();
  final _sizeController = TextEditingController();
  final _categoryController = TextEditingController();
  
  Uint8List? _selectedImageBytes;
  String? _selectedImageName;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _nameController.dispose();
    _priceController.dispose();
    _discountController.dispose();
    _colorController.dispose();
    _sizeController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  String _generateProductNumber() {
    final t = DateTime.now().microsecondsSinceEpoch;
    return 'P${(t % 100000000).toString().padLeft(8, '0')}'; 
  }

  Future<void> _pickImage() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.image,
      );

      if (result != null) {
        setState(() {
          _selectedImageBytes = result.files.single.bytes;
          if (_selectedImageBytes == null && result.files.single.path != null) {
             _selectedImageBytes = File(result.files.single.path!).readAsBytesSync();
          }
          _selectedImageName = result.files.single.name;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error picking image: $e')),
      );
    }
  }

  Future<void> _handleManualSubmit() async {
    if (!_manualFormKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      final user = context.read<AuthService>().currentUser;
      if (user == null) return;

      String? imageUrl;
      if (_selectedImageBytes != null && _selectedImageName != null) {
         imageUrl = await context.read<DbService>().uploadProductImage(
           user.uid, 
           _selectedImageBytes!, 
           _selectedImageName!
         );
      }
      
      final productNumber = _generateProductNumber();

      final productData = {
        'productName': _nameController.text.trim(),
        'productNumber': productNumber,
        'price': double.parse(_priceController.text.trim()),
        'discount': double.tryParse(_discountController.text.trim()) ?? 0.0,
        'color': _colorController.text.trim(),
        'size': _sizeController.text.trim(),
        'category': _categoryController.text.trim(),
        'imageUrl': imageUrl,
      };

      await context.read<DbService>().addProduct(user.uid, productData);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Product added successfully'), behavior: SnackBarBehavior.floating),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: ${e.toString()}'), behavior: SnackBarBehavior.floating),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _handleExcelUpload() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls'],
      );

      if (result != null) {
        setState(() => _isLoading = true);
        final fileBytes = result.files.single.bytes;
        
        var excel = Excel.decodeBytes(fileBytes ?? File(result.files.single.path!).readAsBytesSync());

        final user = context.read<AuthService>().currentUser;
        if (user == null) return;

        List<Map<String, dynamic>> productsToAdd = [];

        for (var table in excel.tables.keys) {
           var sheet = excel.tables[table];
           if (sheet == null || sheet.maxRows < 2) continue;

           int nameIdx = -1, priceIdx = -1, discIdx = -1, colorIdx = -1, sizeIdx = -1, catIdx = -1;
           
           var headerRow = sheet.rows[0];
           for (int i = 0; i < headerRow.length; i++) {
             var header = headerRow[i]?.value.toString().toLowerCase().trim() ?? '';
             if (header.contains('name')) nameIdx = i;
             else if (header.contains('price') || header.contains('mrp')) priceIdx = i;
             else if (header.contains('discount')) discIdx = i;
             else if (header.contains('color')) colorIdx = i;
             else if (header.contains('size')) sizeIdx = i;
             else if (header.contains('category')) catIdx = i;
           }

           if (nameIdx == -1 || priceIdx == -1) {
             throw 'Columns "Name" and "Price" are required in Excel.';
           }

           for (int i = 1; i < sheet.rows.length; i++) {
             var row = sheet.rows[i];
             if (row.isEmpty) continue;

             try {
               var priceVal = row[priceIdx]?.value;
               double price = 0;
               if (priceVal is IntCellValue) price = priceVal.value.toDouble();
               else if (priceVal is DoubleCellValue) price = priceVal.value;
               else if (priceVal is TextCellValue) price = double.tryParse(priceVal.value.toString()) ?? 0;
               if (price == 0 && priceVal != null) price = double.tryParse(priceVal.toString()) ?? 0;

               double discount = 0;
               if (discIdx != -1) {
                  var discVal = row[discIdx]?.value;
                   if (discVal is IntCellValue) discount = discVal.value.toDouble();
                   else if (discVal is DoubleCellValue) discount = discVal.value;
                   else if (discVal is TextCellValue) discount = double.tryParse(discVal.value.toString()) ?? 0;
               }
               
               var nameCell = row[nameIdx]?.value;
               String name = '';
               if (nameCell is TextCellValue) name = nameCell.value.toString();
               else if (nameCell is IntCellValue) name = nameCell.value.toString();
               else if (nameCell is DoubleCellValue) name = nameCell.value.toString();
               else if (nameCell != null) name = nameCell.toString();

               if (name.isEmpty) continue;

               String color = '';
               if (colorIdx != -1) {
                  var colorCell = row[colorIdx]?.value;
                  if (colorCell is TextCellValue) color = colorCell.value.toString();
                  else if (colorCell != null) color = colorCell.toString();
               }

               String size = '';
               if (sizeIdx != -1) {
                  var sizeCell = row[sizeIdx]?.value;
                  if (sizeCell != null) size = sizeCell.toString();
               }

               String category = '';
               if (catIdx != -1) {
                  var catCell = row[catIdx]?.value;
                  if (catCell != null) category = catCell.toString();
               }

               if (price > 0) {
                 final uniqueSuffix = (i * 13).toString(); 
                 final itemNumber = 'P${DateTime.now().microsecondsSinceEpoch}$uniqueSuffix';

                 productsToAdd.add({
                   'productName': name,
                   'productNumber': itemNumber,
                   'price': price,
                   'discount': discount,
                   'color': color,
                   'size': size,
                   'category': category,
                 });
               }
             } catch (e) {
               debugPrint('Skipping row $i: $e');
             }
           }
        }

        if (productsToAdd.isNotEmpty) {
          await context.read<DbService>().addProducts(user.uid, productsToAdd);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('${productsToAdd.length} products imported successfully'), behavior: SnackBarBehavior.floating),
            );
            Navigator.pop(context);
          }
        } else {
           throw 'No valid products found in Excel.';
        }
      }
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Import Error'),
            content: Text(e.toString()),
            actions: [TextButton(onPressed: ()=>Navigator.pop(c), child: const Text('OK'))],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Inventory Management', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.primary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: AppTheme.primary,
          indicatorWeight: 3,
          labelStyle: GoogleFonts.outfit(fontWeight: FontWeight.bold),
          tabs: const [
            Tab(text: 'Manual Entry'),
            Tab(text: 'Bulk Import'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildManualForm(),
          _buildExcelUpload(),
        ],
      ),
    );
  }

  Widget _buildManualForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _manualFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Product Details', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            PremiumCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                   GestureDetector(
                    onTap: _pickImage,
                    child: Container(
                      height: 160,
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.withOpacity(0.2)),
                      ),
                      child: _selectedImageBytes != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.memory(_selectedImageBytes!, fit: BoxFit.cover),
                          )
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_photo_alternate_outlined, size: 48, color: AppTheme.primary.withOpacity(0.5)),
                              const SizedBox(height: 12),
                              Text('Add Product Photo', style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.w500)),
                            ],
                          ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  CustomTextField(
                    label: 'Product Name',
                    controller: _nameController,
                    prefixIcon: Icons.shopping_basket_outlined,
                    validator: (v) => v!.isEmpty ? 'Please enter product name' : null,
                  ),
                  const SizedBox(height: 16),
                  CustomTextField(
                    label: 'Category',
                    controller: _categoryController,
                    prefixIcon: Icons.category_outlined,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text('Pricing & Variants', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            PremiumCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          label: 'MRP (₹)',
                          controller: _priceController,
                          prefixIcon: Icons.payments_outlined,
                          keyboardType: TextInputType.number,
                          validator: (v) => v!.isEmpty ? 'Required' : null,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: CustomTextField(
                          label: 'Discount (%)',
                          controller: _discountController,
                          prefixIcon: Icons.percent_rounded,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                   Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          label: 'Color',
                          controller: _colorController,
                          prefixIcon: Icons.palette_outlined,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: CustomTextField(
                          label: 'Size',
                          controller: _sizeController,
                          prefixIcon: Icons.straighten_rounded,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _handleManualSubmit,
                child: _isLoading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('SAVE PRODUCT'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExcelUpload() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          PremiumCard(
            padding: const EdgeInsets.all(32),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.description_outlined, size: 64, color: Colors.green[700]),
                ),
                const SizedBox(height: 24),
                Text(
                  'Excel Bulk Import',
                  style: GoogleFonts.outfit(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Upload your existing inventory file to quickly add multiple products at once.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15,
                    color: Colors.grey[600],
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 32),
                const Divider(),
                const SizedBox(height: 24),
                _buildInstructionRow(Icons.check_circle_outline, 'Required: Product Name & Price'),
                const SizedBox(height: 12),
                _buildInstructionRow(Icons.check_circle_outline, 'Optional: Category, Discount, Color, Size'),
              ],
            ),
          ),
          const SizedBox(height: 32),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _handleExcelUpload,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green[700],
              ),
              icon: _isLoading 
                ? const SizedBox() 
                : const Icon(Icons.file_upload_outlined, color: Colors.white),
              label: _isLoading
                  ? const CircularProgressIndicator(color: Colors.white)
                  : const Text('SELECT EXCEL FILE'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstructionRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 18, color: Colors.green[700]),
        const SizedBox(width: 12),
        Expanded(child: Text(text, style: TextStyle(color: Colors.grey[700], fontSize: 13))),
      ],
    );
  }
}
